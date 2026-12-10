/**
 * Isyaratify — Web Camera & MediaPipe Tasks Vision JS Adapter (ADR 0002)
 *
 * - Berjalan sepenuhnya di perangkat browser pengguna (on-device).
 * - Tidak ada frame gambar/video yang dikirim ke server.
 * - Mendukung aset lokal ter-bundle (`./mediapipe/`) untuk mode offline (FR-16)
 *   yang dimuat secara lazy saat halaman Practice dibuka, dengan fallback CDN
 *   dan fallback otomatis delegate GPU -> CPU.
 */
(function () {
  const LOCAL_MEDIAPIPE_ROOT = new URL('./mediapipe/', document.baseURI).href;
  const LOCAL_VISION_BUNDLE = LOCAL_MEDIAPIPE_ROOT + 'vision_bundle.mjs';
  const LOCAL_WASM_ROOT = LOCAL_MEDIAPIPE_ROOT + 'wasm';
  const LOCAL_MODEL_URL = LOCAL_MEDIAPIPE_ROOT + 'hand_landmarker.task';

  const CDN_VISION_BUNDLE =
    'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14/vision_bundle.mjs';
  const CDN_WASM_ROOT =
    'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14/wasm';
  const CDN_MODEL_URL =
    'https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task';

  // Target ~12 FPS inferensi lokal untuk menjaga responsivitas UI
  const MIN_FRAME_INTERVAL_MS = 82;

  let visionModule = null;
  let handLandmarker = null;
  let mediaStream = null;
  let containerElement = null;
  let activeContainerId = null;
  let videoElement = null;
  let canvasElement = null;
  let rafId = null;
  let isProcessing = false;
  let lastInferenceTime = 0;

  let mirrorPreviewOption = true;
  let showOverlayOption = true;

  function applyElementStyles() {
    const transformValue = mirrorPreviewOption ? 'scaleX(-1)' : 'none';
    if (videoElement) {
      videoElement.style.transform = transformValue;
    }
    if (canvasElement) {
      canvasElement.style.transform = transformValue;
      canvasElement.style.display = showOverlayOption ? 'block' : 'none';
      if (!showOverlayOption) {
        const ctx = canvasElement.getContext('2d');
        if (ctx) {
          ctx.clearRect(0, 0, canvasElement.width, canvasElement.height);
        }
      }
    }
  }

  function setDisplayOptions(mirrorPreview, showOverlay) {
    mirrorPreviewOption = Boolean(mirrorPreview);
    showOverlayOption = Boolean(showOverlay);
    applyElementStyles();
  }

  function attachStreamToVideo() {
    if (!videoElement || !mediaStream) return;
    if (videoElement.srcObject !== mediaStream) {
      videoElement.srcObject = mediaStream;
    }
    const playPromise = videoElement.play();
    if (playPromise && typeof playPromise.catch === 'function') {
      playPromise.catch(function (_) {});
    }
  }

  function ensureContainerElements(containerId) {
    if (
      containerElement &&
      activeContainerId === containerId &&
      videoElement &&
      canvasElement
    ) {
      applyElementStyles();
      attachStreamToVideo();
      setTimeout(attachStreamToVideo, 0);
      return containerElement;
    }

    let container = document.getElementById(containerId);
    if (!container) {
      container = document.createElement('div');
      container.id = containerId;
      container.style.width = '100%';
      container.style.height = '100%';
      container.style.position = 'relative';
      container.style.overflow = 'hidden';
      container.style.backgroundColor = '#111827';
      container.style.borderRadius = '12px';
    } else {
      container.innerHTML = '';
    }

    if (!videoElement) {
      videoElement = document.createElement('video');
      videoElement.setAttribute('playsinline', 'true');
      videoElement.setAttribute('autoplay', 'true');
      videoElement.muted = true;
      videoElement.style.width = '100%';
      videoElement.style.height = '100%';
      videoElement.style.objectFit = 'cover';
    }

    if (!canvasElement) {
      canvasElement = document.createElement('canvas');
      canvasElement.style.position = 'absolute';
      canvasElement.style.top = '0';
      canvasElement.style.left = '0';
      canvasElement.style.width = '100%';
      canvasElement.style.height = '100%';
      canvasElement.style.pointerEvents = 'none';
    }

    applyElementStyles();

    if (videoElement.parentNode !== container) {
      container.appendChild(videoElement);
    }
    if (canvasElement.parentNode !== container) {
      container.appendChild(canvasElement);
    }

    containerElement = container;
    activeContainerId = containerId;
    attachStreamToVideo();
    setTimeout(attachStreamToVideo, 0);
    return container;
  }

  function drawHandOverlay(landmarksList) {
    if (!canvasElement || !videoElement) return;
    if (!showOverlayOption) return;

    const width = videoElement.videoWidth || 640;
    const height = videoElement.videoHeight || 480;
    if (canvasElement.width !== width || canvasElement.height !== height) {
      canvasElement.width = width;
      canvasElement.height = height;
    }
    const ctx = canvasElement.getContext('2d');
    if (!ctx) return;
    ctx.clearRect(0, 0, width, height);

    if (!landmarksList || landmarksList.length === 0) return;

    const connections = [
      [0, 1], [1, 2], [2, 3], [3, 4],
      [0, 5], [5, 6], [6, 7], [7, 8],
      [5, 9], [9, 10], [10, 11], [11, 12],
      [9, 13], [13, 14], [14, 15], [15, 16],
      [13, 17], [17, 18], [18, 19], [19, 20], [0, 17],
    ];

    for (let h = 0; h < landmarksList.length; h++) {
      const pts = landmarksList[h];
      ctx.strokeStyle = h === 0 ? '#38BDF8' : '#34D399';
      ctx.lineWidth = 2.5;
      for (const [i, j] of connections) {
        if (pts[i] && pts[j]) {
          ctx.beginPath();
          ctx.moveTo(pts[i].x * width, pts[i].y * height);
          ctx.lineTo(pts[j].x * width, pts[j].y * height);
          ctx.stroke();
        }
      }
      ctx.fillStyle = '#FDE047';
      for (const pt of pts) {
        ctx.beginPath();
        ctx.arc(pt.x * width, pt.y * height, 3.5, 0, 2 * Math.PI);
        ctx.fill();
      }
    }
  }

  async function createLandmarkerFromSource(bundleUrl, wasmRoot, modelUrl) {
    const mod = await import(bundleUrl);
    const fileset = await mod.FilesetResolver.forVisionTasks(wasmRoot);
    const baseCommon = {
      runningMode: 'VIDEO',
      numHands: 2,
      minHandDetectionConfidence: 0.5,
      minHandPresenceConfidence: 0.5,
      minTrackingConfidence: 0.5,
    };

    try {
      const gpuLandmarker = await mod.HandLandmarker.createFromOptions(fileset, {
        ...baseCommon,
        baseOptions: {
          modelAssetPath: modelUrl,
          delegate: 'GPU',
        },
      });
      visionModule = mod;
      return gpuLandmarker;
    } catch (_) {
      // Fallback otomatis ke CPU apabila WebGL2 / GPU delegate tidak tersedia
      const cpuLandmarker = await mod.HandLandmarker.createFromOptions(fileset, {
        ...baseCommon,
        baseOptions: {
          modelAssetPath: modelUrl,
          delegate: 'CPU',
        },
      });
      visionModule = mod;
      return cpuLandmarker;
    }
  }

  async function loadHandLandmarker() {
    if (handLandmarker) return handLandmarker;
    try {
      handLandmarker = await createLandmarkerFromSource(
        LOCAL_VISION_BUNDLE,
        LOCAL_WASM_ROOT,
        LOCAL_MODEL_URL
      );
      return handLandmarker;
    } catch (localErr) {
      try {
        handLandmarker = await createLandmarkerFromSource(
          CDN_VISION_BUNDLE,
          CDN_WASM_ROOT,
          CDN_MODEL_URL
        );
        return handLandmarker;
      } catch (cdnErr) {
        const msg =
          (cdnErr && cdnErr.message) ||
          (localErr && localErr.message) ||
          String(cdnErr || localErr);
        const err = new Error('Gagal memuat MediaPipe Hand Landmarker: ' + msg);
        err.code = 'MODEL_LOAD_FAILED';
        throw err;
      }
    }
  }

  async function initialize(containerId) {
    if (!window.isSecureContext) {
      const err = new Error(
        'Kamera browser memerlukan konteks aman (HTTPS atau localhost).'
      );
      err.code = 'INSECURE_CONTEXT';
      throw err;
    }
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      const err = new Error('Browser ini tidak mendukung API kamera getUserMedia.');
      err.code = 'CAMERA_UNAVAILABLE';
      throw err;
    }

    ensureContainerElements(containerId);

    try {
      mediaStream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: 'user',
          width: { ideal: 640 },
          height: { ideal: 480 },
        },
        audio: false,
      });
    } catch (e) {
      const name = (e && e.name) || '';
      const err = new Error(
        name === 'NotAllowedError' || name === 'PermissionDeniedError'
          ? 'Izin akses kamera ditolak oleh pengguna.'
          : 'Kamera tidak ditemukan atau sedang dipakai aplikasi lain.'
      );
      err.code =
        name === 'NotAllowedError' || name === 'PermissionDeniedError'
          ? 'PERMISSION_DENIED'
          : 'CAMERA_UNAVAILABLE';
      throw err;
    }

    attachStreamToVideo();
    await videoElement.play().catch(function (_) {});

    try {
      await loadHandLandmarker();
    } catch (e) {
      stopTracks();
      throw e;
    }
  }

  function start(onFrameJson, onError) {
    cancelLoop();
    lastInferenceTime = 0;
    attachStreamToVideo();

    function loop(now) {
      rafId = window.requestAnimationFrame(loop);
      if (isProcessing) return;
      if (now - lastInferenceTime < MIN_FRAME_INTERVAL_MS) return;
      if (videoElement && mediaStream && videoElement.paused) {
        attachStreamToVideo();
      }
      if (!videoElement || videoElement.readyState < 2 || !handLandmarker) return;

      isProcessing = true;
      lastInferenceTime = now;

      try {
        const result = handLandmarker.detectForVideo(videoElement, now);
        const rawLandmarks = (result && result.landmarks) || [];
        const rawWorld = (result && result.worldLandmarks) || [];
        const rawHandedness = (result && result.handednesses) || [];

        drawHandOverlay(rawLandmarks);

        const hands = [];
        const count = Math.min(rawLandmarks.length, 2);
        for (let i = 0; i < count; i++) {
          const lm = rawLandmarks[i];
          if (!lm || lm.length !== 21) continue;

          const handMeta =
            rawHandedness[i] && rawHandedness[i][0] ? rawHandedness[i][0] : null;
          const rawCategory =
            handMeta && (handMeta.categoryName || handMeta.displayName)
              ? String(handMeta.categoryName || handMeta.displayName).toLowerCase()
              : i === 0
              ? 'left'
              : 'right';
          const handedness = rawCategory === 'right' ? 'right' : 'left';
          const score =
            handMeta && typeof handMeta.score === 'number' ? handMeta.score : null;

          const handObj = {
            handedness: handedness,
            landmarks: lm.map((p) => ({
              x: Number(p.x || 0),
              y: Number(p.y || 0),
              z: Number(p.z || 0),
            })),
          };
          if (score !== null && Number.isFinite(score)) {
            handObj.handednessScore = Math.max(0, Math.min(1, score));
          }
          if (rawWorld[i] && rawWorld[i].length === 21) {
            handObj.worldLandmarks = rawWorld[i].map((p) => ({
              x: Number(p.x || 0),
              y: Number(p.y || 0),
              z: Number(p.z || 0),
            }));
          }
          hands.push(handObj);
        }

        const payload = {
          timestamp: new Date().toISOString(),
          hands: hands,
          imageWidth: videoElement.videoWidth || 640,
          imageHeight: videoElement.videoHeight || 480,
          isMirrored: false,
        };
        if (typeof onFrameJson === 'function') {
          onFrameJson(JSON.stringify(payload));
        }
      } catch (err) {
        if (typeof onError === 'function') {
          onError(String(err && err.message ? err.message : err));
        }
      } finally {
        isProcessing = false;
      }
    }

    rafId = window.requestAnimationFrame(loop);
  }

  function cancelLoop() {
    if (rafId !== null) {
      window.cancelAnimationFrame(rafId);
      rafId = null;
    }
    isProcessing = false;
  }

  function stopTracks() {
    if (mediaStream) {
      const tracks = mediaStream.getTracks();
      for (const track of tracks) {
        try {
          track.stop();
        } catch (_) {}
      }
      mediaStream = null;
    }
    if (videoElement) {
      videoElement.srcObject = null;
    }
  }

  function stop() {
    cancelLoop();
    stopTracks();
  }

  function dispose() {
    stop();
    if (handLandmarker && typeof handLandmarker.close === 'function') {
      try {
        handLandmarker.close();
      } catch (_) {}
      handLandmarker = null;
    }
  }

  window.isyaratifyHandTracking = {
    ensureContainerElements: ensureContainerElements,
    initialize: initialize,
    start: start,
    stop: stop,
    dispose: dispose,
    setDisplayOptions: setDisplayOptions,
  };
})();

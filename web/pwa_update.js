
(() => {
  const currentVersion = document
    .querySelector('meta[name="acadease-version"]')
    ?.content;

  if (!currentVersion || currentVersion === "BUILD_VERSION") {
    return;
  }

  let checking = false;
  let dialogOpen = false;
  let dismissedVersion = null;

  async function checkForUpdate() {
    if (checking || dialogOpen || !navigator.onLine) {
      return;
    }

    checking = true;

    try {
      const url = new URL("version.json", document.baseURI);
      url.searchParams.set("t", Date.now());

      const response = await fetch(url, {
        cache: "no-store"
      });

      if (!response.ok) return;

      const data = await response.json();

      if (!data.version || data.build_number == null) {
        return;
      }

      const latestVersion =
        `${data.version}+${data.build_number}`;

      if (
        latestVersion !== currentVersion &&
        latestVersion !== dismissedVersion
      ) {
        showUpdateDialog(latestVersion);
      }
    } catch (error) {
      console.debug("Acadease update check:", error);
    } finally {
      checking = false;
    }
  }

  function showUpdateDialog(version) {
    if (dialogOpen) return;

    dialogOpen = true;

    const dark = window.matchMedia(
      "(prefers-color-scheme: dark)"
    ).matches;

    const overlay = document.createElement("div");

    overlay.style.cssText = `
      position: fixed;
      inset: 0;
      z-index: 2147483647;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
      background: rgba(0,0,0,0.55);
      font-family: Arial, sans-serif;
    `;

    const dialog = document.createElement("div");

    dialog.setAttribute("role", "dialog");
    dialog.setAttribute("aria-modal", "true");
    dialog.setAttribute("aria-label", "Update available");

    dialog.style.cssText = `
      width: 100%;
      max-width: 360px;
      box-sizing: border-box;
      padding: 26px;
      border-radius: 24px;
      background: ${dark ? "#1E293B" : "#FFFFFF"};
      color: ${dark ? "#F1F5F9" : "#192B4A"};
      box-shadow: 0 12px 40px rgba(0,0,0,0.2);
    `;

    dialog.innerHTML = `
      <div style="
        width:52px;
        height:52px;
        border-radius:16px;
        background:linear-gradient(135deg,#2857D9,#559BFF);
        color:white;
        display:flex;
        align-items:center;
        justify-content:center;
        font-size:30px;
      ">↻</div>

      <h2 style="margin:18px 0 8px;">
        Update available
      </h2>

      <p id="acadease-latest-version"
         style="font-size:13px;opacity:0.7;">
      </p>

      <p style="font-size:14px;line-height:1.6;">
        A new version of Acadease is available.
        Finish any ongoing appointment request
        before updating.
      </p>

      <button id="acadease-update-now" style="
        width:100%;
        padding:15px;
        border:0;
        border-radius:12px;
        background:linear-gradient(135deg,#2857D9,#559BFF);
        color:white;
        font-size:15px;
        font-weight:bold;
        cursor:pointer;
      ">Update now</button>

      <button id="acadease-update-later" style="
        width:100%;
        padding:14px;
        margin-top:6px;
        border:0;
        background:transparent;
        color:${dark ? "#93C5FD" : "#2857D9"};
        font-size:14px;
        font-weight:bold;
        cursor:pointer;
      ">Later</button>
    `;

    dialog.querySelector(
      "#acadease-latest-version"
    ).textContent = `Acadease · Version ${version}`;

    overlay.appendChild(dialog);
    document.body.appendChild(overlay);

    dialog.querySelector(
      "#acadease-update-later"
    ).onclick = () => {
      dismissedVersion = version;
      dialogOpen = false;
      overlay.remove();
    };

    dialog.querySelector(
      "#acadease-update-now"
    ).onclick = async (event) => {
      event.currentTarget.disabled = true;
      event.currentTarget.textContent = "Updating...";

      try {
        if ("serviceWorker" in navigator) {
          const registrations =
            await navigator.serviceWorker.getRegistrations();

          for (const registration of registrations) {
            const worker =
              registration.active ||
              registration.waiting ||
              registration.installing;

            if (
              worker &&
              new URL(worker.scriptURL).pathname
                .endsWith("/flutter_service_worker.js")
            ) {
              await registration.unregister();
            }
          }
        }
      } catch (error) {
        console.debug("Service worker cleanup:", error);
      }

      window.location.reload();
    };
  }

  setTimeout(checkForUpdate, 15000);

  setInterval(checkForUpdate, 5 * 60 * 1000);

  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") {
      checkForUpdate();
    }
  });

  window.addEventListener("online", checkForUpdate);
})();

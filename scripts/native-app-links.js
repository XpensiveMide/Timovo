import { App } from "@capacitor/app";

let lastHandledUrl = "";
async function handleAuthUrl(url) {
  if (!url || url === lastHandledUrl) return;
  lastHandledUrl = url;
  if (typeof window.timovoHandleNativeAuthUrl === "function") {
    await window.timovoHandleNativeAuthUrl(url);
  }
}

App.addListener("appUrlOpen", async ({ url }) => {
  await handleAuthUrl(url);
});

App.getLaunchUrl().then(({ url } = {}) => handleAuthUrl(url)).catch((error) => {
  console.warn("TIMOVO launch URL could not be read", error);
});

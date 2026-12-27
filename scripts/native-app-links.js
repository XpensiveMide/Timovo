import { App } from "@capacitor/app";

App.addListener("appUrlOpen", async ({ url }) => {
  if (typeof window.timovoHandleNativeAuthUrl === "function") {
    await window.timovoHandleNativeAuthUrl(url);
  }
});

import AstalNetwork from "gi://AstalNetwork"
import GLib from "gi://GLib"

export function networkIndicator(
  primary: AstalNetwork.Primary,
  wiredIcon: string | null,
  wifiIcon: string | null,
  ssid: string | null,
) {
  if (primary === AstalNetwork.Primary.WIRED) {
    return { icon: wiredIcon ?? "network-wired-symbolic", tooltip: "Ethernet" }
  }
  if (primary === AstalNetwork.Primary.WIFI) {
    return { icon: wifiIcon ?? "network-wireless-offline-symbolic", tooltip: ssid || "Wi-Fi" }
  }
  return { icon: "network-offline-symbolic", tooltip: "Network disconnected" }
}

if (GLib.getenv("MAMBODOT_TEST") === "1") {
  const wired = networkIndicator(AstalNetwork.Primary.WIRED, "wired", "wifi", "ssid")
  const wifi = networkIndicator(AstalNetwork.Primary.WIFI, "wired", "wifi", "ssid")
  const offline = networkIndicator(AstalNetwork.Primary.UNKNOWN, null, null, null)
  if (
    wired.icon !== "wired" || wired.tooltip !== "Ethernet" ||
    wifi.icon !== "wifi" || wifi.tooltip !== "ssid" ||
    offline.icon !== "network-offline-symbolic" || offline.tooltip !== "Network disconnected"
  ) {
    throw new Error("network indicator self-check failed")
  }
}

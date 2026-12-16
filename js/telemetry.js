(function (global) {
  "use strict";

  let endpoint = "";
  try {
    endpoint = global.localStorage.getItem("servicedesk.telemetry.endpoint") || "";
  } catch (_) {}

  function safeRecord(eventName, attributes) {
    if (!endpoint) return;
    try {
      const payload = JSON.stringify({
        event: eventName,
        timestamp: new Date().toISOString(),
        attributes: attributes || {}
      });
      if (navigator.sendBeacon) {
        navigator.sendBeacon(endpoint, new Blob([payload], { type: "application/json" }));
      } else {
        fetch(endpoint, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: payload,
          keepalive: true
        }).catch(function () {});
      }
    } catch (_) {}
  }

  function trackPageLoad() {
    if (global.performance && global.performance.timing) {
      safeRecord("page_load", { navigationType: "document", version: "1.0.0" });
    }
  }

  global.addEventListener("error", function (event) {
    safeRecord("javascript_exception", {
      message: String(event.message || "Unknown error"),
      filename: String(event.filename || ""),
      line: Number(event.lineno || 0)
    });
  });

  global.ServiceDeskTelemetry = {
    safeRecord,
    trackPageLoad,
    setEndpoint: function (value) { endpoint = value || ""; }
  };

  trackPageLoad();
})(window);

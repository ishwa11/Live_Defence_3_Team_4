import http from "k6/http";
import { check, sleep } from "k6";

const target = __ENV.WEBSITE_URL;
if (!target || !/^https?:\/\//i.test(target)) {
  throw new Error("Set WEBSITE_URL to an explicitly approved test target before running k6.");
}

export const options = {
  vus: 5,
  duration: "30s",
  thresholds: {
    http_req_failed: ["rate<0.05"],
    http_req_duration: ["p(95)<500"]
  }
};

export default function () {
  const response = http.get(target);
  check(response, { "status is 200": (r) => r.status === 200 });
  sleep(1);
}

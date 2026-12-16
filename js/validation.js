(function (global) {
  "use strict";

  const EMPLOYEE_PATTERN = /^EMP-[0-9]{4}$/;
  const IMPACT_VALUES = ["Low", "Medium", "High"];

  function setError(fieldName, message) {
    const errorId = fieldName === "employeeId" ? "employee-id-error" : fieldName + "-error";
    const error = document.getElementById(errorId);
    const field = fieldName === "impact"
      ? document.querySelector('input[name="impact"]')
      : document.querySelector('[name="' + fieldName + '"]');
    if (error) error.textContent = message;
    if (fieldName === "impact") {
      document.querySelectorAll('input[name="impact"]').forEach(function (input) {
        input.setAttribute("aria-invalid", message ? "true" : "false");
      });
    } else if (field) {
      field.setAttribute("aria-invalid", message ? "true" : "false");
    }
  }

  function clearErrors() {
    ["employeeId", "category", "subject", "description", "impact"].forEach(function (name) {
      setError(name, "");
    });
  }

  function validateTicket(values, categories) {
    clearErrors();
    let valid = true;
    const supportedCategories = categories.map(function (category) { return category.id; });

    if (!EMPLOYEE_PATTERN.test(values.employeeId)) {
      setError("employeeId", "Enter a valid employee ID in the format EMP-1001.");
      valid = false;
    }
    if (!supportedCategories.includes(values.category)) {
      setError("category", "Select a supported category.");
      valid = false;
    }
    if (!values.subject.trim()) {
      setError("subject", "Enter a subject.");
      valid = false;
    }
    if (!values.description.trim()) {
      setError("description", "Enter a description.");
      valid = false;
    }
    if (!IMPACT_VALUES.includes(values.impact)) {
      setError("impact", "Select Low, Medium or High impact.");
      valid = false;
    }

    return valid;
  }

  global.ServiceDeskValidation = { EMPLOYEE_PATTERN, IMPACT_VALUES, validateTicket, clearErrors };
})(window);

(function (global) {
  "use strict";

  const transitions = {
    "Open": ["In Progress"],
    "In Progress": ["Resolved"],
    "Resolved": ["Closed"],
    "Closed": []
  };

  function getNextStatus(status) {
    const next = transitions[status];
    return next && next.length ? next[0] : null;
  }

  function canTransition(from, to) {
    return Array.isArray(transitions[from]) && transitions[from].includes(to);
  }

  function transitionTicket(ticket, to) {
    if (!canTransition(ticket.status, to)) {
      return { ok: false, message: "Invalid status transition." };
    }
    const timestamp = new Date().toISOString();
    ticket.status = to;
    ticket.updatedAt = timestamp;
    ticket.history = Array.isArray(ticket.history) ? ticket.history : [];
    ticket.history.push({ status: to, timestamp: timestamp });
    return { ok: true, ticket: ticket };
  }

  global.ServiceDeskLifecycle = { transitions, getNextStatus, canTransition, transitionTicket };
})(window);

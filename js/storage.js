(function (global) {
  "use strict";

  const STORAGE_KEY = "servicedesk.tickets.v1";

  function isTicket(ticket) {
    return ticket &&
      typeof ticket.reference === "string" &&
      typeof ticket.employeeId === "string" &&
      typeof ticket.category === "string" &&
      typeof ticket.subject === "string" &&
      typeof ticket.description === "string" &&
      typeof ticket.impact === "string" &&
      typeof ticket.status === "string" &&
      typeof ticket.createdAt === "string";
  }

  function readTickets() {
    try {
      const raw = global.localStorage.getItem(STORAGE_KEY);
      if (!raw) return [];
      const parsed = JSON.parse(raw);
      if (!Array.isArray(parsed)) throw new Error("Ticket data is not an array");
      if (!parsed.every(isTicket)) throw new Error("Ticket data contains invalid records");
      return parsed;
    } catch (error) {
      try {
        global.localStorage.removeItem(STORAGE_KEY);
      } catch (_) {
        // Storage may be unavailable; the application can still run in memory.
      }
      return [];
    }
  }

  function writeTickets(tickets) {
    try {
      global.localStorage.setItem(STORAGE_KEY, JSON.stringify(tickets));
      return true;
    } catch (error) {
      return false;
    }
  }

  global.ServiceDeskStorage = { STORAGE_KEY, readTickets, writeTickets };
})(window);

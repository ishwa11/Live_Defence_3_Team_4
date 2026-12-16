(function (global) {
  "use strict";

  let categories = [];
  let tickets = [];

  function setCategories(value) {
    categories = value;
  }

  function generateReference() {
    let token;
    if (global.crypto && global.crypto.getRandomValues) {
      const bytes = new Uint32Array(1);
      global.crypto.getRandomValues(bytes);
      token = bytes[0].toString(36).toUpperCase();
    } else {
      token = Math.random().toString(36).slice(2).toUpperCase();
    }
    return "SDP-" + token.padStart(6, "0").slice(0, 8);
  }

  function loadTickets() {
    tickets = ServiceDeskStorage.readTickets();
    return tickets;
  }

  function saveTickets() {
    return ServiceDeskStorage.writeTickets(tickets);
  }

  function statusClass(status) {
    return "status-" + status.toLowerCase().replace(/\s+/g, "-");
  }

  function calculatePriority(impact) {
    if (impact === "High") return "P1";
    if (impact === "Medium") return "P2";
    if (impact === "Low") return "P3";
    throw new RangeError("Cannot calculate priority for an unsupported impact.");
  }

  function getPriority(ticket) {
    return ticket.priority || calculatePriority(ticket.impact);
  }

  function escapeText(value) {
    return String(value);
  }

  function createTicket(values) {
    if (!ServiceDeskValidation.validateTicket(values, categories)) {
      ServiceDeskTelemetry.safeRecord("ticket_submission_failure", { reason: "validation" });
      return { ok: false };
    }

    let reference;
    do {
      reference = generateReference();
    } while (tickets.some(function (ticket) { return ticket.reference === reference; }));

    const timestamp = new Date().toISOString();
    const ticket = {
      reference: reference,
      employeeId: values.employeeId.trim().toUpperCase(),
      category: values.category,
      subject: values.subject.trim(),
      description: values.description.trim(),
      impact: values.impact,
      priority: calculatePriority(values.impact),
      status: "Open",
      createdAt: timestamp,
      updatedAt: timestamp,
      history: [{ status: "Open", timestamp: timestamp }]
    };

    tickets.push(ticket);
    if (!saveTickets()) {
      tickets.pop();
      ServiceDeskTelemetry.safeRecord("ticket_submission_failure", { reason: "storage" });
      return { ok: false, storageError: true };
    }

    ServiceDeskTelemetry.safeRecord("ticket_submission_success", {
      reference: reference,
      category: ticket.category,
      impact: ticket.impact
    });
    return { ok: true, ticket: ticket };
  }

  function getCategoryName(categoryId) {
    const category = categories.find(function (item) { return item.id === categoryId; });
    return category ? category.name : categoryId;
  }

  function formatDate(value) {
    const date = new Date(value);
    return isNaN(date.getTime()) ? "Unknown" : date.toLocaleString();
  }

  function renderConfirmation(ticket) {
    const container = document.getElementById("confirmation");
    container.replaceChildren();

    const heading = document.createElement("h1");
    heading.id = "confirmation-heading";
    heading.className = "success";
    heading.textContent = "Ticket submitted";
    const ref = document.createElement("p");
    ref.innerHTML = "<strong>Ticket reference:</strong> ";
    ref.append(document.createTextNode(ticket.reference));

    const grid = document.createElement("dl");
    grid.className = "detail-grid";
    [
      ["Employee ID", ticket.employeeId],
      ["Category", getCategoryName(ticket.category)],
      ["Subject", ticket.subject],
      ["Description", ticket.description],
      ["Impact", ticket.impact],
      ["Priority", getPriority(ticket)],
      ["Created", formatDate(ticket.createdAt)],
      ["Status", ticket.status]
    ].forEach(function (item) {
      const dt = document.createElement("dt");
      dt.textContent = item[0];
      const dd = document.createElement("dd");
      dd.textContent = escapeText(item[1]);
      grid.append(dt, dd);
    });

    const actions = document.createElement("div");
    actions.className = "hero-actions";
    const viewButton = document.createElement("button");
    viewButton.type = "button";
    viewButton.className = "button primary";
    viewButton.textContent = "View My Tickets";
    viewButton.dataset.view = "tickets";
    const anotherButton = document.createElement("button");
    anotherButton.type = "button";
    anotherButton.className = "button secondary";
    anotherButton.textContent = "Create Another Ticket";
    anotherButton.dataset.view = "create";
    actions.append(viewButton, anotherButton);

    container.append(heading, ref, grid, actions);
  }

  function filterTickets(filters) {
    const reference = (filters.reference || "").trim().toUpperCase();
    return tickets.filter(function (ticket) {
      const categoryMatch = !filters.category || ticket.category === filters.category;
      const statusMatch = !filters.status || ticket.status === filters.status;
      const referenceMatch = !reference || ticket.reference.toUpperCase().includes(reference);
      return categoryMatch && statusMatch && referenceMatch;
    });
  }

  function ticketCard(ticket, includeTransition) {
    const card = document.createElement("article");
    card.className = "ticket-card";

    const titleArea = document.createElement("div");
    const heading = document.createElement("h3");
    heading.textContent = ticket.reference;
    const subject = document.createElement("div");
    subject.textContent = ticket.subject;
    titleArea.append(heading, subject);

    const category = document.createElement("div");
    category.textContent = getCategoryName(ticket.category);
    category.className = "ticket-meta";

    const impact = document.createElement("div");
    impact.className = "impact";
    impact.textContent = ticket.impact + " impact";

    const priority = document.createElement("div");
    priority.className = "ticket-meta";
    priority.textContent = "Priority: " + getPriority(ticket);

    const status = document.createElement("span");
    status.className = "status " + statusClass(ticket.status);
    status.textContent = ticket.status;

    const actions = document.createElement("div");
    const details = document.createElement("button");
    details.type = "button";
    details.className = "text-button";
    details.textContent = "View details";
    details.dataset.ticketDetails = ticket.reference;
    actions.append(details);

    if (includeTransition) {
      const next = ServiceDeskLifecycle.getNextStatus(ticket.status);
      if (next) {
        const transition = document.createElement("button");
        transition.type = "button";
        transition.className = "text-button";
        transition.textContent = "Move to " + next;
        transition.dataset.ticketTransition = ticket.reference;
        actions.append(document.createElement("br"), transition);
      }
    }

    card.append(titleArea, category, impact, priority, status, actions);
    return card;
  }

  function renderTicketResults(filtered) {
    const container = document.getElementById("ticket-results");
    container.replaceChildren();
    if (!filtered.length) {
      const empty = document.createElement("div");
      empty.className = "empty-state";
      empty.textContent = "No tickets match the selected filters.";
      container.append(empty);
      return;
    }
    filtered
      .slice()
      .sort(function (a, b) { return new Date(b.createdAt) - new Date(a.createdAt); })
      .forEach(function (ticket) { container.append(ticketCard(ticket, true)); });
  }

  function applyFilters() {
    renderTicketResults(filterTickets({
      category: document.getElementById("category-filter").value,
      status: document.getElementById("status-filter").value,
      reference: document.getElementById("reference-filter").value
    }));
  }

  function transition(reference) {
    const ticket = tickets.find(function (item) { return item.reference === reference; });
    if (!ticket) return;
    const next = ServiceDeskLifecycle.getNextStatus(ticket.status);
    if (!next) return;
    const result = ServiceDeskLifecycle.transitionTicket(ticket, next);
    if (!result.ok) {
      global.ServiceDeskApp.showToast("Invalid status transition.");
      return;
    }
    if (!saveTickets()) {
      global.ServiceDeskApp.showToast("The status could not be saved.");
      return;
    }
    applyFilters();
    global.ServiceDeskApp.renderAll();
  }

  function renderDetails(reference) {
    const ticket = tickets.find(function (item) { return item.reference === reference; });
    if (!ticket) return;
    const container = document.getElementById("ticket-details");
    container.replaceChildren();

    const heading = document.createElement("h1");
    heading.id = "details-heading";
    heading.textContent = ticket.reference;
    const card = document.createElement("div");
    card.className = "details-card";
    const grid = document.createElement("dl");
    grid.className = "detail-grid";
    [
      ["Employee ID", ticket.employeeId],
      ["Category", getCategoryName(ticket.category)],
      ["Subject", ticket.subject],
      ["Description", ticket.description],
      ["Impact", ticket.impact],
      ["Priority", getPriority(ticket)],
      ["Status", ticket.status],
      ["Created", formatDate(ticket.createdAt)],
      ["Last updated", formatDate(ticket.updatedAt)]
    ].forEach(function (item) {
      const dt = document.createElement("dt");
      dt.textContent = item[0];
      const dd = document.createElement("dd");
      dd.textContent = item[1];
      grid.append(dt, dd);
    });

    const historyHeading = document.createElement("h2");
    historyHeading.textContent = "Status history";
    const history = document.createElement("ol");
    history.className = "history";
    (ticket.history || []).forEach(function (entry) {
      const li = document.createElement("li");
      li.textContent = entry.status + " - " + formatDate(entry.timestamp);
      history.append(li);
    });
    card.append(grid, historyHeading, history);
    container.append(heading, card);
  }

  global.ServiceDeskTickets = {
    setCategories,
    loadTickets,
    createTicket,
    renderConfirmation,
    applyFilters,
    renderTicketResults,
    filterTickets,
    ticketCard,
    transition,
    renderDetails,
    getCategoryName,
    formatDate
  };
})(window);

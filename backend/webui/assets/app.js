/**
 * Igris webapp — thin client for the FastAPI backend.
 *
 * Same-origin fetches to /api/v1/*. Persistence lives in the backend (SQLite
 * by default), so reloading the page or restarting the server preserves state.
 */

const API = "/api/v1";

const state = {
  tasks: [],
  goals: [],
  timeline: null,
  filter: "active",
  search: "",
  assistantHistory: [],
  form: { priority: 3, energy: "MEDIUM", goalPriority: 3 },
  breakdown: { goalId: null, goalName: "", skill: 0.2, intensity: 0.5, burnout: 0.2, plan: null },
};

const PRIORITY_LABELS = {
  1: "Very high",
  2: "High",
  3: "Medium",
  4: "Low",
  5: "Very low",
};
const PRIORITY_COLORS = {
  1: "var(--p1)",
  2: "var(--p2)",
  3: "var(--p3)",
  4: "var(--p4)",
  5: "var(--p5)",
};

/* -----------------------------------------------------------
 * DOM helpers
 * --------------------------------------------------------- */

const $ = (id) => document.getElementById(id);
const escapeHtml = (s) => String(s).replace(/[&<>"']/g, (c) =>
  ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c])
);
const el = (html) => {
  const t = document.createElement("template");
  t.innerHTML = html.trim();
  return t.content.firstElementChild;
};

/* Small inline icons */
const ICONS = {
  clock: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/></svg>`,
  flag: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><line x1="4" y1="22" x2="4" y2="15"/></svg>`,
  calendar: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/></svg>`,
  tag: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20.59 13.41l-7.17 7.17a2 2 0 01-2.83 0L2 12V2h10l8.59 8.59a2 2 0 010 2.82z"/><line x1="7" y1="7" x2="7.01" y2="7"/></svg>`,
  bolt: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M13 2L3 14h9l-1 8 10-12h-9l1-8z"/></svg>`,
  check: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>`,
  trash: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-2 14a2 2 0 01-2 2H9a2 2 0 01-2-2L5 6"/><path d="M10 11v6M14 11v6"/></svg>`,
  edit: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M11 4H4a2 2 0 00-2 2v14a2 2 0 002 2h14a2 2 0 002-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 013 3L12 15l-4 1 1-4 9.5-9.5z"/></svg>`,
  x: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M18 6L6 18M6 6l12 12"/></svg>`,
  info: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/></svg>`,
  alert: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10.29 3.86L1.82 18a2 2 0 001.71 3h16.94a2 2 0 001.71-3L13.71 3.86a2 2 0 00-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/></svg>`,
  spark: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>`,
};

/* -----------------------------------------------------------
 * Toast
 * --------------------------------------------------------- */

function toast(message, kind = "info") {
  const icon = kind === "success" ? ICONS.check : kind === "error" ? ICONS.alert : ICONS.info;
  const node = el(`<div class="toast ${kind}">${icon}<span></span></div>`);
  node.querySelector("span").textContent = message;
  $("toastRoot").appendChild(node);
  setTimeout(() => {
    node.classList.add("leaving");
    node.addEventListener("animationend", () => node.remove(), { once: true });
  }, 3200);
}

function setStatus(text, kind = "muted") {
  $("statusText").textContent = text;
  const dot = $("statusDot");
  dot.classList.remove("online", "error");
  if (kind === "online") dot.classList.add("online");
  if (kind === "error") dot.classList.add("error");
}

/* -----------------------------------------------------------
 * API
 * --------------------------------------------------------- */

async function api(path, options = {}) {
  const opts = {
    headers: { "Content-Type": "application/json", ...(options.headers || {}) },
    ...options,
  };
  if (opts.body && typeof opts.body !== "string") opts.body = JSON.stringify(opts.body);
  const res = await fetch(API + path, opts);
  if (!res.ok) {
    let msg = `${res.status} ${res.statusText}`;
    try {
      const body = await res.json();
      if (body?.error?.message) msg = body.error.message;
      else if (body?.detail) msg = typeof body.detail === "string" ? body.detail : JSON.stringify(body.detail);
    } catch { /* ignore */ }
    throw new Error(msg);
  }
  if (res.status === 204) return null;
  return res.json();
}

const tasksApi = {
  list: () => api("/tasks"),
  create: (payload) => api("/tasks", { method: "POST", body: payload }),
  update: (id, payload) => api(`/tasks/${id}`, { method: "PUT", body: payload }),
  remove: (id) => api(`/tasks/${id}`, { method: "DELETE" }),
};
const goalsApi = {
  list: () => api("/goals"),
  create: (payload) => api("/goals", { method: "POST", body: payload }),
  remove: (id) => api(`/goals/${id}`, { method: "DELETE" }),
};
const timelineApi = {
  today: async () => {
    const r = await fetch("/api/v1/timeline/today");
    if (!r.ok) return null;
    return r.json();
  },
  reschedule: () => api("/reschedule", { method: "POST", body: {} }),
};
const assistantApi = {
  chat: (message) => api("/assistant/chat", { method: "POST", body: { message } }),
};
const breakdownApi = {
  preview: (goalId, options) => api(`/goals/${goalId}/breakdown`, { method: "POST", body: options }),
  apply: (goalId, options) => api(`/goals/${goalId}/breakdown/apply`, { method: "POST", body: options }),
};

/* -----------------------------------------------------------
 * Formatters
 * --------------------------------------------------------- */

function fmtDeadline(iso) {
  if (!iso) return "";
  const d = new Date(iso);
  const now = new Date();
  const sameDay = d.toDateString() === now.toDateString();
  const tomorrow = new Date(now); tomorrow.setDate(now.getDate() + 1);
  const isTomorrow = d.toDateString() === tomorrow.toDateString();
  const time = d.toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" });
  if (sameDay) return `Today ${time}`;
  if (isTomorrow) return `Tomorrow ${time}`;
  return d.toLocaleString(undefined, { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit" });
}
function fmtTime(iso) {
  return new Date(iso).toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" });
}
function fmtDuration(min) {
  if (min < 60) return `${min}m`;
  const h = Math.floor(min / 60);
  const m = min % 60;
  return m ? `${h}h ${m}m` : `${h}h`;
}
function deadlineUrgency(iso) {
  if (!iso) return null;
  const diff = (new Date(iso) - new Date()) / 3600000;
  if (diff < 0) return "danger";
  if (diff < 24) return "warn";
  return "muted";
}
function greeting() {
  const h = new Date().getHours();
  if (h < 5) return "Good night";
  if (h < 12) return "Good morning";
  if (h < 18) return "Good afternoon";
  return "Good evening";
}
function todayLabel() {
  return new Date().toLocaleDateString(undefined, { weekday: "long", month: "long", day: "numeric" });
}

/* -----------------------------------------------------------
 * Rendering: stats, goals, tasks, timeline
 * --------------------------------------------------------- */

function renderHeader() {
  $("greeting").textContent = greeting() + ",";
  $("pageTitle").textContent = todayLabel();
}

function renderStats() {
  const active = state.tasks.filter(t => t.status !== "COMPLETED" && t.status !== "SKIPPED");
  const doneToday = state.tasks.filter(t => {
    if (t.status !== "COMPLETED") return false;
    if (!t.completed_at) return false;
    return new Date(t.completed_at).toDateString() === new Date().toDateString();
  });
  const plannedMinutes = state.timeline?.blocks
    ? state.timeline.blocks.filter(b => b.kind === "TASK").reduce((sum, b) => {
        return sum + Math.max((new Date(b.end_time) - new Date(b.start_time)) / 60000, 0);
      }, 0)
    : 0;

  $("statActive").textContent = active.length;
  $("statDone").textContent = doneToday.length;
  $("statPlanned").textContent = fmtDuration(Math.round(plannedMinutes));

  $("countActive").textContent = active.length;
  $("countDone").textContent = state.tasks.filter(t => t.status === "COMPLETED").length;
  $("countAll").textContent = state.tasks.length;
}

function renderGoals() {
  const list = $("goalsList");
  list.innerHTML = "";
  if (!state.goals.length) {
    list.innerHTML = `<li class="goals-empty">No goals yet. Tasks work fine without them.</li>`;
  } else {
    const sorted = [...state.goals].sort((a, b) => a.priority - b.priority);
    for (const g of sorted) {
      const taskCount = state.tasks.filter(t => t.goal_id === g.id).length;
      const item = el(`
        <li class="goal-item">
          <span class="goal-dot" style="background: ${PRIORITY_COLORS[g.priority] || "var(--p3)"}"></span>
          <span class="goal-name"></span>
          <span class="goal-count">${taskCount}</span>
          <span class="goal-actions">
            <button class="goal-breakdown" title="Break down into tasks">${ICONS.spark}</button>
            <button class="goal-remove" title="Delete goal">${ICONS.x}</button>
          </span>
        </li>
      `);
      item.querySelector(".goal-name").textContent = g.name;
      item.querySelector(".goal-breakdown").addEventListener("click", () => openBreakdownModal(g));
      item.querySelector(".goal-remove").addEventListener("click", () => deleteGoal(g));
      list.appendChild(item);
    }
  }

  // Sync goal <select> in the new-task form.
  const select = $("taskGoal");
  const currentValue = select.value;
  select.innerHTML = '<option value="">— None —</option>';
  for (const g of state.goals) {
    const opt = document.createElement("option");
    opt.value = g.id;
    opt.textContent = g.name;
    select.appendChild(opt);
  }
  if (state.goals.some(g => g.id === currentValue)) select.value = currentValue;
}

function taskMatchesFilter(t) {
  if (state.filter === "completed") return t.status === "COMPLETED";
  if (state.filter === "active") return t.status !== "COMPLETED" && t.status !== "SKIPPED";
  return true;
}
function taskMatchesSearch(t) {
  const q = state.search.trim().toLowerCase();
  if (!q) return true;
  const goal = state.goals.find(g => g.id === t.goal_id);
  return t.title.toLowerCase().includes(q) || (goal && goal.name.toLowerCase().includes(q));
}

function renderTasks() {
  const list = $("taskList");
  const empty = $("taskEmpty");
  const filtered = state.tasks
    .filter(taskMatchesFilter)
    .filter(taskMatchesSearch)
    .sort((a, b) => {
      const doneA = a.status === "COMPLETED" ? 1 : 0;
      const doneB = b.status === "COMPLETED" ? 1 : 0;
      if (doneA !== doneB) return doneA - doneB;
      if (a.today_order != null && b.today_order != null) return a.today_order - b.today_order;
      if (a.today_order != null) return -1;
      if (b.today_order != null) return 1;
      if (a.deadline && b.deadline) return new Date(a.deadline) - new Date(b.deadline);
      if (a.deadline) return -1;
      if (b.deadline) return 1;
      return (b.score || 0) - (a.score || 0);
    });

  list.innerHTML = "";
  if (filtered.length === 0) {
    if (state.tasks.length === 0) {
      empty.classList.remove("hidden");
    } else {
      empty.classList.add("hidden");
      list.appendChild(el(`<li class="empty-inline">${ICONS.info}<span>No tasks match this filter.</span></li>`));
    }
    return;
  }
  empty.classList.add("hidden");

  for (const task of filtered) list.appendChild(renderTaskCard(task));
}

function renderTaskCard(task) {
  const goal = state.goals.find(g => g.id === task.goal_id);
  const priority = task.priority || 3;
  const completed = task.status === "COMPLETED";
  const urgency = deadlineUrgency(task.deadline);
  const urgencyClass = urgency === "danger" ? "chip--danger" : urgency === "warn" ? "chip--warn" : "";

  const card = el(`
    <li class="task ${completed ? "task--completed" : ""}" data-priority="${priority}">
      <button class="task-checkbox ${completed ? "checked" : ""}" title="Toggle complete">${ICONS.check}</button>
      <span class="task-priority-bar"></span>
      <div class="task-body">
        <div class="task-title"></div>
        <div class="task-meta"></div>
      </div>
      <div class="task-actions">
        <button class="icon-btn danger" data-action="delete" title="Delete">${ICONS.trash}</button>
      </div>
    </li>
  `);
  card.querySelector(".task-title").textContent = task.title;

  const meta = card.querySelector(".task-meta");
  meta.appendChild(el(`<span class="meta-chip">${ICONS.clock}${fmtDuration(task.duration)}</span>`));
  meta.appendChild(el(`<span class="meta-chip">${ICONS.flag}<span></span></span>`)).querySelector("span").textContent = PRIORITY_LABELS[priority];
  if (task.deadline) {
    const chip = el(`<span class="meta-chip ${urgencyClass}">${ICONS.calendar}<span></span></span>`);
    chip.querySelector("span").textContent = fmtDeadline(task.deadline);
    meta.appendChild(chip);
  }
  if (task.energy_level === "HIGH") {
    meta.appendChild(el(`<span class="meta-chip">${ICONS.bolt}Deep focus</span>`));
  }
  if (goal) {
    const chip = el(`<span class="meta-chip chip--goal">${ICONS.tag}<span></span></span>`);
    chip.querySelector("span").textContent = goal.name;
    meta.appendChild(chip);
  }

  card.querySelector(".task-checkbox").addEventListener("click", () => toggleComplete(task, card));
  card.querySelector('[data-action="delete"]').addEventListener("click", () => deleteTask(task, card));
  return card;
}

function renderTimeline() {
  const wrap = $("timeline");
  const empty = $("timelineEmpty");
  const meta = $("timelineMeta");
  wrap.innerHTML = "";

  const blocks = state.timeline?.blocks || [];
  if (blocks.length === 0) {
    empty.classList.remove("hidden");
    meta.textContent = todayLabel();
    return;
  }
  empty.classList.add("hidden");

  const taskBlocks = blocks.filter(b => b.kind === "TASK");
  const totalMin = taskBlocks.reduce((sum, b) => sum + (new Date(b.end_time) - new Date(b.start_time)) / 60000, 0);
  meta.textContent = `${taskBlocks.length} block${taskBlocks.length !== 1 ? "s" : ""} • ${fmtDuration(Math.round(totalMin))} planned`;

  const now = new Date();
  const sorted = [...blocks].sort((a, b) => new Date(a.start_time) - new Date(b.start_time));

  for (const block of sorted) {
    const start = new Date(block.start_time);
    const end = new Date(block.end_time);
    const isNow = start <= now && end > now;
    const task = state.tasks.find(t => t.id === block.task_id);
    const title = task ? task.title : (block.kind === "BUFFER" ? "Buffer" : "Free");
    const duration = Math.round((end - start) / 60000);

    const item = el(`
      <div class="timeline-block timeline-block--${block.kind || "TASK"} ${isNow ? "timeline-block--now" : ""}">
        <div class="timeline-time">
          <div>${fmtTime(block.start_time)}</div>
          <div class="timeline-time-end">${fmtTime(block.end_time)}</div>
        </div>
        <div class="timeline-block-body">
          <div class="timeline-block-title"></div>
          <div class="timeline-block-duration">${fmtDuration(duration)}${isNow ? '<span class="now-badge">NOW</span>' : ""}</div>
        </div>
      </div>
    `);
    item.querySelector(".timeline-block-title").textContent = title;
    wrap.appendChild(item);
  }
}

function renderAssistantHistory() {
  const wrap = $("assistantHistory");
  wrap.innerHTML = "";
  for (const msg of state.assistantHistory) {
    const div = el(`<div class="bubble bubble--${msg.role} ${msg.pending ? "bubble--pending" : ""}"></div>`);
    div.textContent = msg.text;
    wrap.appendChild(div);
  }
  wrap.scrollTop = wrap.scrollHeight;
}

/* -----------------------------------------------------------
 * Actions
 * --------------------------------------------------------- */

async function refreshAll(showToast = false) {
  setStatus("Loading…");
  try {
    const [tasks, goals, timeline] = await Promise.all([
      tasksApi.list(),
      goalsApi.list(),
      timelineApi.today().catch(() => null),
    ]);
    state.tasks = tasks || [];
    state.goals = goals || [];
    state.timeline = timeline;
    renderHeader();
    renderStats();
    renderGoals();
    renderTasks();
    renderTimeline();
    setStatus(`Ready · ${state.tasks.length} task${state.tasks.length !== 1 ? "s" : ""}`, "online");
    if (showToast) toast("Refreshed", "success");
  } catch (err) {
    setStatus("Backend offline", "error");
    toast(err.message || "Failed to load", "error");
  }
}

async function toggleComplete(task, cardEl) {
  const newStatus = task.status === "COMPLETED" ? "PENDING" : "COMPLETED";
  // Optimistic UI: toggle instantly, refresh in background.
  cardEl.classList.toggle("task--completed");
  cardEl.querySelector(".task-checkbox").classList.toggle("checked");
  try {
    await tasksApi.update(task.id, { status: newStatus });
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
    await refreshAll();
  }
}

async function deleteTask(task, cardEl) {
  const ok = await confirmDialog({
    title: "Delete task?",
    body: `"${task.title}" will be permanently removed.`,
    okLabel: "Delete",
  });
  if (!ok) return;
  cardEl.classList.add("task--removing");
  await new Promise(r => setTimeout(r, 180));
  try {
    await tasksApi.remove(task.id);
    toast("Task deleted", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
    await refreshAll();
  }
}

async function deleteGoal(goal) {
  const ok = await confirmDialog({
    title: "Delete goal?",
    body: `"${goal.name}" will be removed. Tasks linked to it keep their entries.`,
    okLabel: "Delete",
  });
  if (!ok) return;
  try {
    await goalsApi.remove(goal.id);
    toast("Goal deleted", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
  }
}

async function handleTaskSubmit(evt) {
  evt.preventDefault();
  const btn = $("addTaskBtn");
  btn.disabled = true;
  try {
    const deadlineRaw = $("taskDeadline").value;
    const payload = {
      title: $("taskTitle").value.trim(),
      duration: parseInt($("taskDuration").value, 10),
      priority: state.form.priority,
      energy_level: state.form.energy,
      deadline: deadlineRaw ? new Date(deadlineRaw).toISOString() : null,
      goal_id: $("taskGoal").value || null,
      can_split: $("taskSplit").checked,
    };
    await tasksApi.create(payload);
    closeModal("taskModal");
    toast("Task added", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
  } finally {
    btn.disabled = false;
  }
}

async function handleGoalSubmit(evt) {
  evt.preventDefault();
  const name = $("goalName").value.trim();
  if (!name) return;
  try {
    await goalsApi.create({ name, priority: state.form.goalPriority });
    closeModal("goalModal");
    toast("Goal added", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
  }
}

async function handleReschedule() {
  const btn = $("rescheduleBtn");
  btn.disabled = true;
  const original = btn.innerHTML;
  btn.innerHTML = `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="animation: spin 900ms linear infinite"><polyline points="23 4 23 10 17 10"/><polyline points="1 20 1 14 7 14"/><path d="M3.51 9a9 9 0 0114.85-3.36L23 10M1 14l4.64 4.36A9 9 0 0020.49 15"/></svg><span>Rebuilding…</span>`;
  try {
    await timelineApi.reschedule();
    toast("Timeline rebuilt", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
  } finally {
    btn.disabled = false;
    btn.innerHTML = original;
  }
}

async function handleAssistant(evt) {
  evt.preventDefault();
  const input = $("assistantMessage");
  const message = input.value.trim();
  if (!message) return;

  state.assistantHistory.push({ role: "user", text: message });
  state.assistantHistory.push({ role: "assistant", text: "Thinking", pending: true });
  renderAssistantHistory();
  input.value = "";
  input.style.height = "auto";

  try {
    const res = await assistantApi.chat(message);
    // Replace pending bubble.
    state.assistantHistory[state.assistantHistory.length - 1] = {
      role: "assistant",
      text: res.reply || "Done.",
    };
    if (res.tasks) state.tasks = res.tasks;
    if (res.goals) state.goals = res.goals;
    state.timeline = await timelineApi.today().catch(() => state.timeline);
    renderHeader(); renderStats(); renderGoals(); renderTasks(); renderTimeline();
    renderAssistantHistory();
  } catch (err) {
    state.assistantHistory[state.assistantHistory.length - 1] = {
      role: "assistant",
      text: "Sorry, " + err.message,
    };
    renderAssistantHistory();
  }
}

/* -----------------------------------------------------------
 * Goal breakdown
 * --------------------------------------------------------- */

const CATEGORY_LABELS = {
  LEARNING: "Learning", HEALTH: "Health", CAREER: "Career", FITNESS: "Fitness",
  FINANCE: "Finance", CREATIVE: "Creative", STARTUP: "Startup", HABIT: "Habit",
  TRANSFORMATION: "Transformation", GENERAL: "General",
};

function openBreakdownModal(goal) {
  state.breakdown = { goalId: goal.id, goalName: goal.name, skill: 0.2, intensity: 0.5, burnout: 0.2, plan: null };
  $("breakdownGoalName").textContent = goal.name;
  $("bdWeeklyHours").value = 6;
  $("bdTargetDate").value = "";
  syncSegmented("bdSkillSelector", "0.2");
  syncSegmented("bdIntensitySelector", "0.5");
  syncSegmented("bdBurnoutSelector", "0.2");
  $("breakdownPreview").classList.add("hidden");
  $("breakdownPreview").innerHTML = "";
  $("breakdownLoading").classList.add("hidden");
  $("bdApplyBtn").classList.add("hidden");
  $("breakdownSummary").textContent = "";
  openModal("breakdownModal");
}

function currentBreakdownOptions() {
  const targetDate = $("bdTargetDate").value;
  return {
    weekly_availability_hours: parseFloat($("bdWeeklyHours").value) || 6,
    target_date: targetDate || null,
    current_skill_level: state.breakdown.skill,
    preferred_intensity: state.breakdown.intensity,
    burnout_risk: state.breakdown.burnout,
  };
}

async function generateBreakdown() {
  const { goalId } = state.breakdown;
  if (!goalId) return;
  const btn = $("bdGenerateBtn");
  btn.disabled = true;
  $("breakdownPreview").classList.add("hidden");
  $("breakdownLoading").classList.remove("hidden");
  $("bdApplyBtn").classList.add("hidden");
  try {
    const plan = await breakdownApi.preview(goalId, currentBreakdownOptions());
    state.breakdown.plan = plan;
    renderBreakdownPreview(plan);
    $("breakdownLoading").classList.add("hidden");
    $("breakdownPreview").classList.remove("hidden");
    $("bdApplyBtn").classList.remove("hidden");
    $("bdApplyBtn").textContent = `Add ${plan.task_count} task${plan.task_count !== 1 ? "s" : ""} to my plan`;
    $("breakdownSummary").textContent =
      `${plan.objective_count} objectives · ${plan.milestone_count} milestones · ${plan.task_count} tasks · ~${plan.blueprint.estimated_horizon_weeks} weeks`;
    btn.innerHTML = `${ICONS.spark} Regenerate`;
  } catch (err) {
    $("breakdownLoading").classList.add("hidden");
    toast(err.message, "error");
  } finally {
    btn.disabled = false;
  }
}

function renderBreakdownPreview(plan) {
  const wrap = $("breakdownPreview");
  wrap.innerHTML = "";

  // Blueprint
  const bp = plan.blueprint;
  const blueprint = el(`<div class="blueprint"></div>`);
  blueprint.appendChild(el(`<span class="blueprint-chip accent"><strong>${escapeHtml(CATEGORY_LABELS[bp.category] || bp.category)}</strong></span>`));
  blueprint.appendChild(el(`<span class="blueprint-chip">Complexity <strong>${escapeHtml(bp.complexity.toLowerCase())}</strong></span>`));
  blueprint.appendChild(el(`<span class="blueprint-chip">Style <strong>${escapeHtml(bp.execution_style.toLowerCase().replace(/_/g, " "))}</strong></span>`));
  blueprint.appendChild(el(`<span class="blueprint-chip">~<strong>${bp.estimated_horizon_weeks}</strong> weeks</span>`));
  wrap.appendChild(blueprint);

  // Objectives + milestones (roadmap)
  const milestoneByObjective = {};
  for (const m of plan.milestones) milestoneByObjective[m.objective_id] = m;

  const objSection = el(`<div><div class="breakdown-section-title">Roadmap <span class="count-badge">${plan.objective_count}</span></div><div class="roadmap"></div></div>`);
  const roadmap = objSection.querySelector(".roadmap");
  for (const obj of plan.objectives) {
    const milestone = milestoneByObjective[obj.id];
    const item = el(`
      <div class="roadmap-item">
        <div class="roadmap-head">
          <span class="roadmap-title"></span>
          ${milestone ? `<span class="roadmap-week">Week ${milestone.target_week}</span>` : ""}
        </div>
        <div class="roadmap-desc"></div>
        <div class="roadmap-outcome">${ICONS.check}<span></span></div>
      </div>
    `);
    item.querySelector(".roadmap-title").textContent = obj.title;
    item.querySelector(".roadmap-desc").textContent = obj.description;
    item.querySelector(".roadmap-outcome span").textContent = obj.measurable_outcome;
    roadmap.appendChild(item);
  }
  wrap.appendChild(objSection);

  // Generated tasks
  const taskSection = el(`<div><div class="breakdown-section-title">Tasks Igris will create <span class="count-badge">${plan.task_count}</span></div><div class="gen-tasks"></div></div>`);
  const genTasks = taskSection.querySelector(".gen-tasks");
  for (const t of plan.tasks) {
    const item = el(`
      <div class="gen-task">
        <span class="gen-task-stage">S${t.progressive_stage}</span>
        <div class="gen-task-body">
          <div class="gen-task-title"></div>
          <div class="gen-task-meta">
            <span>${fmtDuration(t.estimated_duration)}</span>
            <span>${escapeHtml(t.energy_requirement.toLowerCase())} energy</span>
            <span>${escapeHtml(t.focus_requirement.toLowerCase())} focus</span>
          </div>
        </div>
        ${t.quick_win ? `<span class="gen-task-qw">QUICK WIN</span>` : ""}
      </div>
    `);
    item.querySelector(".gen-task-title").textContent = t.title;
    genTasks.appendChild(item);
  }
  wrap.appendChild(taskSection);

  // Adaptation notes
  if (plan.adaptation_notes && plan.adaptation_notes.length) {
    const notesSection = el(`<div><div class="breakdown-section-title">Why this shape</div><div class="adaptation-notes"></div></div>`);
    const notes = notesSection.querySelector(".adaptation-notes");
    for (const note of plan.adaptation_notes) {
      const n = el(`<div class="adaptation-note">${ICONS.info}<span></span></div>`);
      n.querySelector("span").textContent = note;
      notes.appendChild(n);
    }
    wrap.appendChild(notesSection);
  }
}

async function applyBreakdown() {
  const { goalId } = state.breakdown;
  if (!goalId) return;
  const btn = $("bdApplyBtn");
  btn.disabled = true;
  const original = btn.textContent;
  btn.textContent = "Adding…";
  try {
    const res = await breakdownApi.apply(goalId, currentBreakdownOptions());
    closeModal("breakdownModal");
    toast(res.message || "Tasks added", "success");
    await refreshAll();
  } catch (err) {
    toast(err.message, "error");
  } finally {
    btn.disabled = false;
    btn.textContent = original;
  }
}

/* -----------------------------------------------------------
 * Modals
 * --------------------------------------------------------- */

function openModal(id) {
  const modal = $(id);
  modal.classList.remove("hidden");
  // Focus first input.
  requestAnimationFrame(() => {
    const focusable = modal.querySelector("input, select, textarea, button.btn--primary");
    if (focusable) focusable.focus();
  });
}
function closeModal(id) {
  $(id).classList.add("hidden");
}
function closeAllModals() {
  document.querySelectorAll(".modal").forEach(m => m.classList.add("hidden"));
}

function openTaskModal() {
  // Reset form to sensible defaults.
  $("taskForm").reset();
  $("taskDuration").value = 60;
  state.form.priority = 3;
  state.form.energy = "MEDIUM";
  syncSegmented("prioritySelector", 3);
  syncSegmented("energySelector", "MEDIUM");
  openModal("taskModal");
}

function openGoalModal() {
  $("goalForm").reset();
  state.form.goalPriority = 3;
  syncSegmented("goalPrioritySelector", 3);
  openModal("goalModal");
}

let confirmResolver = null;
function confirmDialog({ title, body, okLabel = "Confirm" }) {
  $("confirmTitle").textContent = title;
  $("confirmBody").textContent = body;
  $("confirmOk").textContent = okLabel;
  openModal("confirmModal");
  return new Promise((resolve) => { confirmResolver = resolve; });
}
function resolveConfirm(value) {
  if (confirmResolver) { confirmResolver(value); confirmResolver = null; }
  closeModal("confirmModal");
}

/* -----------------------------------------------------------
 * Segmented controls
 * --------------------------------------------------------- */

function syncSegmented(groupId, value) {
  const group = $(groupId);
  group.querySelectorAll(".segment").forEach(seg => {
    const active = String(seg.dataset.value) === String(value);
    seg.classList.toggle("segment--active", active);
  });
}
function wireSegmented(groupId, onChange) {
  $(groupId).addEventListener("click", (e) => {
    const seg = e.target.closest(".segment");
    if (!seg) return;
    syncSegmented(groupId, seg.dataset.value);
    onChange(seg.dataset.value);
  });
}

/* -----------------------------------------------------------
 * Wire up
 * --------------------------------------------------------- */

function wireGlobal() {
  // Task filters
  document.querySelectorAll(".tab").forEach(tab => {
    tab.addEventListener("click", () => {
      document.querySelectorAll(".tab").forEach(t => t.classList.remove("tab--active"));
      tab.classList.add("tab--active");
      state.filter = tab.dataset.filter;
      renderTasks();
    });
  });

  // Search
  $("taskSearch").addEventListener("input", (e) => {
    state.search = e.target.value;
    renderTasks();
  });

  // Buttons
  $("newTaskBtn").addEventListener("click", openTaskModal);
  $("emptyAddBtn").addEventListener("click", openTaskModal);
  $("newGoalBtn").addEventListener("click", openGoalModal);
  $("rescheduleBtn").addEventListener("click", handleReschedule);

  // Forms
  $("taskForm").addEventListener("submit", handleTaskSubmit);
  $("goalForm").addEventListener("submit", handleGoalSubmit);
  $("assistantForm").addEventListener("submit", handleAssistant);

  // Assistant suggestions
  document.querySelectorAll(".suggestion").forEach(s => {
    s.addEventListener("click", () => {
      $("assistantMessage").value = s.textContent;
      $("assistantMessage").focus();
    });
  });

  // Assistant textarea auto-resize + Enter to send
  const ta = $("assistantMessage");
  ta.addEventListener("input", () => {
    ta.style.height = "auto";
    ta.style.height = Math.min(ta.scrollHeight, 120) + "px";
  });
  ta.addEventListener("keydown", (e) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      $("assistantForm").requestSubmit();
    }
  });

  // Segmented controls
  wireSegmented("prioritySelector", v => { state.form.priority = parseInt(v, 10); });
  wireSegmented("energySelector", v => { state.form.energy = v; });
  wireSegmented("goalPrioritySelector", v => { state.form.goalPriority = parseInt(v, 10); });

  // Breakdown modal
  wireSegmented("bdSkillSelector", v => { state.breakdown.skill = parseFloat(v); });
  wireSegmented("bdIntensitySelector", v => { state.breakdown.intensity = parseFloat(v); });
  wireSegmented("bdBurnoutSelector", v => { state.breakdown.burnout = parseFloat(v); });
  $("bdGenerateBtn").addEventListener("click", generateBreakdown);
  $("bdApplyBtn").addEventListener("click", applyBreakdown);

  // Close buttons + backdrop
  document.querySelectorAll("[data-close]").forEach(btn => {
    btn.addEventListener("click", () => {
      // Confirm modal has special resolution
      if (btn.closest("#confirmModal")) resolveConfirm(false);
      else closeAllModals();
    });
  });
  $("confirmOk").addEventListener("click", () => resolveConfirm(true));

  // Keyboard shortcuts
  document.addEventListener("keydown", (e) => {
    if (e.target.tagName === "INPUT" || e.target.tagName === "TEXTAREA" || e.target.tagName === "SELECT") {
      // Ctrl/Cmd+Enter inside task modal submits.
      if ((e.metaKey || e.ctrlKey) && e.key === "Enter") {
        const openModalEl = document.querySelector(".modal:not(.hidden)");
        if (openModalEl) {
          const form = openModalEl.querySelector("form");
          if (form) { e.preventDefault(); form.requestSubmit(); }
        }
      }
      if (e.key === "Escape") {
        if (document.querySelector(".modal:not(.hidden)")) {
          closeAllModals();
          resolveConfirm(false);
        }
      }
      return;
    }
    if (e.key === "Escape") { closeAllModals(); resolveConfirm(false); return; }
    if (e.key === "n" || e.key === "N") { e.preventDefault(); openTaskModal(); }
    if (e.key === "r" || e.key === "R") { e.preventDefault(); handleReschedule(); }
    if (e.key === "/") { e.preventDefault(); $("taskSearch").focus(); }
  });

  // Spinner keyframes (declared here so I don't touch CSS for one animation).
  const style = document.createElement("style");
  style.textContent = "@keyframes spin { to { transform: rotate(360deg); } }";
  document.head.appendChild(style);
}

document.addEventListener("DOMContentLoaded", () => {
  wireGlobal();
  refreshAll();

  // Periodic timeline refresh so the "now" indicator moves.
  setInterval(() => { renderTimeline(); renderStats(); }, 60000);
});

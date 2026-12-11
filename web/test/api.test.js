import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../server.js";

async function login(base, loginName) {
  const response = await fetch(`${base}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ login: loginName, password: "Zarya-2026" }),
  });
  const cookie = response.headers.get("set-cookie").split(";")[0];
  const body = await response.json();
  return { cookie, status: response.status, body };
}

async function call(base, cookie, url, options = {}) {
  const response = await fetch(`${base}${url}`, {
    ...options,
    headers: { "Content-Type": "application/json", Cookie: cookie, ...(options.headers || {}) },
  });
  const text = await response.text();
  let body = text;
  try { body = JSON.parse(text); } catch { /* csv */ }
  return { status: response.status, body };
}

function listen(port) {
  const server = createApp().listen(port);
  const base = `http://127.0.0.1:${port}`;
  return { server, base };
}

test("тест 1. вход и админ-панель", async (t) => {
  const { server, base } = listen(3091);
  t.after(() => new Promise((resolve) => server.close(resolve)));

  const bad = await fetch(`${base}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ login: "admin", password: "нет" }),
  });
  assert.equal(bad.status, 401);

  const injection = await fetch(`${base}/api/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ login: "admin' OR '1'='1", password: "Zarya-2026" }),
  });
  assert.equal(injection.status, 401);

  const admin = await login(base, "admin");
  assert.equal(admin.status, 200);
  assert.equal(admin.body.role, "admin_db");
  const users = await call(base, admin.cookie, "/api/users");
  assert.equal(users.status, 200);
  assert.ok(users.body.some((row) => row.login === "admin"));
  const audit = await call(base, admin.cookie, "/api/audit");
  assert.equal(audit.status, 200);
  const backup = await call(base, admin.cookie, "/api/backup", { method: "POST", body: "{}" });
  assert.equal(backup.status, 200);
  assert.ok(backup.body.fileName.endsWith(".sql"));
  const cards = await call(base, admin.cookie, "/api/patients");
  assert.equal(cards.status, 403);
});

test("тест 2. пользователь 1 и пользователь 2", async (t) => {
  const { server, base } = listen(3092);
  t.after(() => new Promise((resolve) => server.close(resolve)));

  const user1 = await login(base, "belova");
  assert.equal(user1.body.role, "reception");
  const patients = await call(base, user1.cookie, "/api/patients");
  assert.equal(patients.status, 200);
  assert.ok(patients.body.some((item) => item.full_name.includes("Морозова")));

  const stamp = String(Date.now()).slice(-10);
  const created = await call(base, user1.cookie, "/api/patients", {
    method: "POST",
    body: JSON.stringify({
      fullName: "Тестова Пользователь Одна",
      birthDate: "2001-02-03",
      phone: "+7-900-200-00-01",
      omsPolicy: `71${stamp}`,
      gestationalWeeks: 18,
      bloodGroup: "A(II)",
      allergyNote: "",
    }),
  });
  assert.equal(created.status, 200);

  const user2 = await login(base, "smirnova");
  assert.equal(user2.body.role, "doctor");
  const doctorEdit = await call(base, user2.cookie, `/api/patients/${created.body.id}`, {
    method: "PATCH",
    body: JSON.stringify({ gestationalWeeks: 19 }),
  });
  assert.equal(doctorEdit.status, 403);
  const cannotAdmit = await call(base, user2.cookie, "/api/stays/admit", {
    method: "POST",
    body: JSON.stringify({ patientId: created.body.id, bedId: 1 }),
  });
  assert.equal(cannotAdmit.status, 403);

  const beds = await call(base, user1.cookie, "/api/beds");
  const freeBed = beds.body.find((bed) => bed.status === "free");
  assert.ok(freeBed);
  const admitted = await call(base, user1.cookie, "/api/stays/admit", {
    method: "POST",
    body: JSON.stringify({ patientId: created.body.id, bedId: freeBed.bed_id }),
  });
  assert.equal(admitted.status, 200);
});

test("тест 3. пользователь 3 и пользователь 4", async (t) => {
  const { server, base } = listen(3093);
  t.after(() => new Promise((resolve) => server.close(resolve)));

  const user3 = await login(base, "orlova");
  assert.equal(user3.body.role, "head");
  const summary = await call(base, user3.cookie, "/api/summary?from=2026-01-01&to=2026-12-31");
  assert.equal(summary.status, 200);
  assert.ok(summary.body.some((row) => row.department_name === "Родильное отделение"));
  const csv = await call(base, user3.cookie, "/api/summary.csv?from=2026-01-01&to=2026-12-31");
  assert.equal(csv.status, 200);
  assert.match(String(csv.body), /Родильное отделение/);
  const patientsHead = await call(base, user3.cookie, "/api/patients");
  assert.equal(patientsHead.status, 403);

  const user4 = await login(base, "morozova");
  assert.equal(user4.body.role, "patient");
  const foreign = await call(base, user4.cookie, "/api/patients");
  assert.equal(foreign.status, 403);
  const slots = await call(base, user4.cookie, "/api/slots");
  assert.equal(slots.status, 200);
  assert.ok(slots.body.every((slot) => slot.status === "free" || slot.patient_id === user4.body.patientId));
  const mine = await call(base, user4.cookie, "/api/stays");
  assert.equal(mine.status, 200);
});

test("тест 4. импорт, маскировка, SQL-копия", async (t) => {
  const { server, base } = listen(3094);
  t.after(() => new Promise((resolve) => server.close(resolve)));

  const user1 = await login(base, "belova");
  const admin = await login(base, "admin");
  const user2 = await login(base, "smirnova");
  const stamp = String(Date.now()).slice(-10);
  const imported = await call(base, user1.cookie, "/api/patients/import", {
    method: "POST",
    body: JSON.stringify({
      csv: `full_name,birth_date,phone,oms_policy,registered_on,gestational_weeks,blood_group,allergy_note\nТестова Реда Удаловна,2000-01-02,+70000000000,77${stamp},2026-01-01,12,I,нет\n`,
    }),
  });
  assert.equal(imported.status, 200);
  const cards = await call(base, user1.cookie, "/api/patients?sort=date");
  const card = cards.body.find((item) => item.full_name === "Тестова Реда Удаловна");
  assert.ok(card);
  assert.equal(String(card.phone).startsWith("enc:"), false);
  const patched = await call(base, user1.cookie, `/api/patients/${card.id}`, {
    method: "PATCH",
    body: JSON.stringify({ phone: "+70000000001", gestationalWeeks: 13, allergyNote: "нет", bloodGroup: "I" }),
  });
  assert.equal(patched.status, 200);
  const masked = await call(base, user2.cookie, "/api/patients");
  assert.equal(masked.status, 200);
  assert.match(masked.body[0].oms_policy, /\*/);
  const removed = await call(base, user1.cookie, `/api/patients/${card.id}`, { method: "DELETE" });
  assert.equal(removed.status, 200);

  const importedSql = await call(base, admin.cookie, "/api/backup/import", {
    method: "POST",
    body: JSON.stringify({ fileName: "probe.sql", sql: "CREATE TABLE probe_import(id int); INSERT INTO probe_import VALUES (7);" }),
  });
  assert.equal(importedSql.status, 200);
  assert.equal(importedSql.body.database, "zarya_restore");
  const blocked = await call(base, admin.cookie, "/api/backup/import", {
    method: "POST",
    body: JSON.stringify({ sql: "DROP DATABASE zarya;" }),
  });
  assert.equal(blocked.status, 400);
});

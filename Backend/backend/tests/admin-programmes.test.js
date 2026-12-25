import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { api, resetDb, seedBaseline, createUser, tokenFor, bearer, prisma } from './helpers/setup.js';

let token;

before(async () => {
  await resetDb();
  await seedBaseline();
  await createUser({
    email: 'programme.admin@test.local',
    role: 'ADMIN',
    adminAccess: 'ACTIVE',
    hasMonthlyAccess: false,
  });
  token = await tokenFor('programme.admin@test.local');
});

test('admin can create and update an annual programme with the editor fields', async () => {
  const created = await api()
    .post('/api/v1/admin/programmes')
    .set(bearer(token))
    .send({
      title: 'Test Growth Plan 2028',
      year: 2028,
      ministry: 'Test Ministry',
      annualPrayerFocus: 'Prayer and growth',
      dailyAffirmation: 'I will grow daily.',
      startDate: '2028-01-01',
      endDate: '2028-12-31',
      status: 'DRAFT',
    });

  assert.equal(created.status, 201, JSON.stringify(created.body));
  assert.equal(created.body.programme.title, 'Test Growth Plan 2028');
  assert.equal(created.body.programme.ministry, 'Test Ministry');
  assert.equal(created.body.programme.annualPrayerFocus, 'Prayer and growth');

  const id = created.body.programme.id;
  const updated = await api()
    .patch(`/api/v1/admin/programmes/${id}`)
    .set(bearer(token))
    .send({ title: 'Updated Growth Plan 2028', ministry: 'Updated Ministry' });

  assert.equal(updated.status, 200, JSON.stringify(updated.body));
  assert.equal(updated.body.programme.title, 'Updated Growth Plan 2028');
  assert.equal(updated.body.programme.ministry, 'Updated Ministry');
  assert.ok(await prisma.programme.findUnique({ where: { id } }));
});

test('admin programme save rejects an end date before the start date', async () => {
  const response = await api()
    .post('/api/v1/admin/programmes')
    .set(bearer(token))
    .send({
      title: 'Invalid Date Range',
      year: 2029,
      ministry: 'Test Ministry',
      startDate: '2029-12-31',
      endDate: '2029-01-01',
    });

  assert.equal(response.status, 400);
  assert.equal(response.body.error.code, 'VALIDATION_ERROR');
});

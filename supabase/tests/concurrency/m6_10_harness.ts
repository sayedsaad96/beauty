import { equal } from "node:assert/strict";
import type { RequestBody } from "../../functions/_shared/validate.ts";
import {
  createFixture,
  type Fixture,
  type Harness,
  request,
  slot,
} from "./_harness.ts";

export interface AgreementFixture {
  agreement: string;
  version: string;
  model: string;
  signer: string;
  session: string;
  casting: string;
}

export interface CollaborationFixture extends Fixture {
  signers: string[];
  models: string[];
  area: string;
}

export const collabSlot = (iteration: number) => slot(iteration, 0);
export const collabEnd = (iteration: number) => slot(iteration, 120);

function syntheticPhone(): string {
  // auth.users.phone is unique in Supabase.  Keep this valid E.164 and random
  // rather than reusing lane numbers across independent 200-iteration suites.
  return "+201" +
    Array.from(crypto.getRandomValues(new Uint8Array(8)), (n) => String(n % 10))
      .join("");
}

export function confirmRequest(
  a: AgreementFixture,
  expectedVersion = 1,
): RequestBody {
  return request(
    "collaboration.confirmAgreement",
    a.agreement,
    expectedVersion,
    {
      agreement_version_id: a.version,
    },
  );
}

/**
 * Extends the standard disposable M3 booking fixture with signers and verified
 * synthetic models.  It deliberately uses distinct signer profile rows: M6-10
 * takes those locks before the casting lock, so sharing an actor would hide a
 * real casting-capacity race.
 */
export async function createCollaborationFixture(
  h: Harness,
  options: { signers?: number; models?: number } = {},
): Promise<CollaborationFixture> {
  const f = await createFixture(h, 1, { primaryResourceType: "STUDIO" });
  const signers = Array.from(
    { length: options.signers ?? 3 },
    () => crypto.randomUUID(),
  );
  const models = Array.from(
    { length: options.models ?? 3 },
    () => crypto.randomUUID(),
  );
  const people = [...signers, ...models];
  const area = crypto.randomUUID();
  await h.admin.begin(async (tx) => {
    for (const [index, id] of people.entries()) {
      await tx`insert into auth.users(id,phone,phone_confirmed_at) values (${id}::uuid,${syntheticPhone()},clock_timestamp())`;
      // The auth-user trigger provisions profiles; only decorate that row.
      await tx`update public.profiles set display_name=${`Race ${
        index + 1
      }`} where user_id=${id}::uuid`;
    }
    await tx`update auth.users set phone=${syntheticPhone()},phone_confirmed_at=clock_timestamp()
      where id=${f.clients[0]}::uuid`;
    await tx`insert into public.areas(id,level,name_ar) values (${area}::uuid,'GOVERNORATE',${`Race ${
      area.slice(0, 8)
    }`})`;
    await tx`update public.brands set trust_status='ACTIVE' where id=${f.brand}::uuid`;
    for (const signer of signers) {
      const membership = crypto.randomUUID();
      await tx`insert into public.brand_memberships(id,brand_id,user_id,member_role,status)
        values (${membership}::uuid,${f.brand}::uuid,${signer}::uuid,'MANAGER','ACTIVE')`;
      await tx`insert into public.branch_permissions(membership_id,branch_id,permission)
        values (${membership}::uuid,${f.branch}::uuid,'SIGN_COLLABORATION')`;
    }
    for (const [index, model] of models.entries()) {
      const media = crypto.randomUUID();
      await tx`insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
        values (${media}::uuid,'MODEL',${model}::uuid,'model-media',${`race/${model}/full`},${`race/${model}/thumb`},'image/jpeg',100,100,100,'READY')`;
      await tx`insert into public.model_profiles(user_id,display_name,area_id,profile_photo_media_id,eligibility_state)
        values (${model}::uuid,${`Model ${
        index + 1
      }`},${area}::uuid,${media}::uuid,'ELIGIBLE')`;
      await tx`insert into private.local_verification_subjects(user_id) values (${model}::uuid)`;
      await tx`insert into public.verification_checks(subject_user_id,purpose,method,provider,reference_media_version,provider_session_id,result,checked_at,expires_at)
        values (${model}::uuid,'FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL',1,${`race-${model}`},'PASSED',clock_timestamp()-interval '1 second',clock_timestamp()+interval '1 day')`;
    }
  });
  return { ...f, signers, models, area };
}

export async function createReadyAgreement(
  h: Harness,
  f: CollaborationFixture,
  input: {
    model: string;
    signer: string;
    iteration: number;
    modelSlots?: number;
    resource?: string | null;
    casting?: string;
    session?: string;
  },
): Promise<AgreementFixture> {
  const casting = input.casting ?? crypto.randomUUID();
  const session = input.session ?? crypto.randomUUID();
  const application = crypto.randomUUID();
  const agreement = crypto.randomUUID();
  const version = crypto.randomUUID();
  const start = collabSlot(input.iteration);
  const end = collabEnd(input.iteration);
  const terms = {
    model_window: { starts_at: start, ends_at: end },
    venue: {
      type: "STUDIO",
      name: "Race studio",
      address_text: "Race address",
    },
    compensation: {
      type: "PAID",
      payer: "BRAND",
      payee: "MODEL",
      amount: 100,
      currency: "EGP",
      due_at: end,
    },
    deliverables: [{
      type: "PHOTO",
      quantity: 1,
      owed_by: "MODEL",
      due_at: end,
    }],
    responsibilities: { brand: ["Studio"], model: ["Attend"] },
    rights: [{ scope: "PORTFOLIO", allowed: true, limits: {} }],
  };
  await h.admin.begin(async (tx) => {
    if (!input.casting) {
      await tx`insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
        values (${casting}::uuid,${f.brand}::uuid,${f.branch}::uuid,${f.owner}::uuid,'Race casting','Synthetic','EDITORIAL','STUDIO','Race studio','Race address',
          ${f.area}::uuid,${start}::timestamptz,${end}::timestamptz,${
        input.modelSlots ?? 1
      },'PAID','Manual','INVITE_ONLY','PUBLISHED',clock_timestamp())`;
      await tx`insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
        values (${session}::uuid,${casting}::uuid,${f.brand}::uuid,${f.branch}::uuid,${start}::timestamptz,${end}::timestamptz)`;
      if (input.resource) {
        await tx`insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
          values (${session}::uuid,${f.brand}::uuid,${f.branch}::uuid,${input.resource}::uuid,1)`;
      }
    }
    await tx`insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status)
      values (${application}::uuid,${casting}::uuid,${input.model}::uuid,'INVITED','ACCEPTED')`;
    await tx`insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id,agreement_status)
      values (${agreement}::uuid,${session}::uuid,${casting}::uuid,${application}::uuid,${input.model}::uuid,${f.brand}::uuid,'READY_TO_CONFIRM')`;
    await tx`insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
      values (${version}::uuid,${agreement}::uuid,1,${
      JSON.stringify(terms)
    }::text::jsonb,${input.signer}::uuid)`;
    await tx`update public.collaboration_agreements set active_version_id=${version}::uuid where id=${agreement}::uuid`;
    await tx`insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values
      (${version}::uuid,'BRAND',${input.signer}::uuid),(${version}::uuid,'MODEL',${input.model}::uuid)`;
  });
  return {
    agreement,
    version,
    model: input.model,
    signer: input.signer,
    session,
    casting,
  };
}

export async function assertAgreementAtomicity(
  h: Harness,
  a: AgreementFixture,
  confirmed: boolean,
) {
  const [state] = await h.admin`
    select a.agreement_status, a.confirmed_version_id::text as confirmed_version_id,
      (select count(*)::int from public.model_busy_slots b where b.agreement_id=a.id and b.status='ACTIVE') as busy,
      (select count(*)::int from public.collaboration_deliverables d where d.agreement_id=a.id) as deliverables,
      (select count(*)::int from public.agreement_fulfillments x where x.agreement_id=a.id) as fulfillment,
      (select count(*)::int from public.agreement_payment_summaries x where x.agreement_id=a.id) as payment
    from public.collaboration_agreements a where a.id=${a.agreement}::uuid`;
  equal(state.agreement_status, confirmed ? "CONFIRMED" : "READY_TO_CONFIRM");
  equal(state.confirmed_version_id, confirmed ? a.version : null);
  equal(state.busy, confirmed ? 1 : 0);
  equal(state.deliverables, confirmed ? 1 : 0);
  equal(state.fulfillment, confirmed ? 1 : 0);
  equal(state.payment, confirmed ? 1 : 0);
}

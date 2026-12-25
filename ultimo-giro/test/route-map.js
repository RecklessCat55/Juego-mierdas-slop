'use strict';
const assert = require('assert');
const G = require('../src/core.js');
const { playRun, shopListo } = require('./balance.js');
const BASELINE_LOOT = ['temple', 'filo', 'pulso', 'engrase', 'rodamiento', 'contrapeso', 'cicatriz', 'cartera'];
const KITS = ['clasica', 'brava', 'pesada'];
const SEEDS = 50;
const WAGER = { goal: 1.08, stake: 4, reward: 6 };
const TUNE_FORCE = 1.10;

function play(run, repair, tune = false) {
  const d = G.startDuel(run);
  const persistentForce = G.buildStats(run).fuerza;
  if (repair) {
    const oldMax = d.P.giroMax;
    const oldSpin = d.P.giro;
    d.P.giro *= 1.15;
    d.P.giroMax *= 1.15;
    assert(Math.abs(d.P.giroMax - oldMax * 1.15) < 1e-8, 'repair raises max Spin by 15%');
    assert(Math.abs(d.P.giro - oldSpin * 1.15) < 1e-8, 'repair restores 15% of current Spin');
  }
  if (tune) {
    const oldForce = d.S.fuerza;
    d.S.fuerza *= TUNE_FORCE;
    assert(Math.abs(d.S.fuerza - oldForce * TUNE_FORCE) < 1e-8, 'tune raises Force by 10% for this duel');
    assert.strictEqual(G.buildStats(run).fuerza, persistentForce, 'temporary tune does not rewrite the saved build');
  }
  G.launch(d, G.rnd(0, G.TAU), 0.87);
  while (!d.over) G.physStep(d, G.CFG.dt);
  return { d, res: G.finishDuel(run, d) };
}

function recordWagerGold(run, amount, stage) {
  run.gold += amount;
  if (run.ledger) {
    if (amount > 0) run.ledger.in += amount;
    else run.ledger.out -= amount;
    run.ledger.entries.push([stage, 'duelo', amount, run.gold]);
    if (run.ledger.entries.length > 32) run.ledger.entries.shift();
  }
}


function route(seed, kit, firstStop, secondStop) {
  G.setSeed(seed);
  const run = G.createRun({ seed, kit });
  const firstBaseGoal = run.next.goal;
  if (firstStop === 'workshop') {
    const oldLevel = run.lv.anillo;
    assert(G.upgrade(run, 'anillo'), 'workshop must use the real ring upgrade');
    assert.strictEqual(run.lv.anillo, oldLevel + 1);
  } else {
    assert.strictEqual(firstStop, 'wager');
    assert(run.gold >= WAGER.stake, 'the wager requires its 4 ◈ stake');
    recordWagerGold(run, -WAGER.stake, run.stage);
    run.next.goal = Math.round(run.next.goal * WAGER.goal);
    assert.strictEqual(run.next.goal, Math.round(firstBaseGoal * WAGER.goal), 'wager raises the current duel goal by 8%');
  }

  const first = play(run, false);
  assert.strictEqual(run.ledger.in - run.ledger.out, run.gold, 'ledger reconciles after the first duel');
  if (!first.res.win) return { cleared: false, lostAt: 1, gold: run.gold, tuned: false, repaired: false };
  assert.strictEqual(first.d.goal, Math.round(firstBaseGoal * (firstStop === 'wager' ? WAGER.goal : 1)), 'the route modifier applies only to the first duel');
  if (firstStop === 'wager') recordWagerGold(run, WAGER.reward, first.d.info.stage);
  assert.strictEqual(run.stage, 1, 'first stop cannot skip or add a duel');
  assert.strictEqual(run.next.idx, 1);

  shopListo(run); // the normal engine shop remains independent of the route event
  const tuned = secondStop === 'tune';
  const repaired = secondStop === 'repair';
  assert(tuned || repaired, 'second stop is one of two exclusive temporary events');
  const second = play(run, repaired, tuned);
  assert.strictEqual(run.ledger.in - run.ledger.out, run.gold, 'run ledger reconciles after the second duel');
  if (!second.res.win) return { cleared: false, lostAt: 2, gold: run.gold, tuned, repaired };
  assert.strictEqual(run.stage, 2, 'second stop cannot skip or add a duel');
  assert.strictEqual(run.next.idx, 2);
  assert.strictEqual(run.next.boss, true, 'the third duel must be a boss');

  shopListo(run);
  const boss = G.simulate(run, undefined, 0.87);
  assert.strictEqual(boss.info.idx, 2);
  assert.strictEqual(boss.info.boss, true);
  const bossResult = G.finishDuel(run, boss);
  assert.strictEqual(run.ledger.in - run.ledger.out, run.gold, 'run ledger reconciles after the mandatory boss');
  if (bossResult.win && run.loot) G.takeLoot(run, 0);
  assert(run.stage === 3 || run.over, 'route ends only after the mandatory boss');
  if (!run.over) assert(G.isValidRunState(run), 'successful district run should remain valid');
  return { cleared: bossResult.win, lostAt: bossResult.win ? null : 3, gold: run.gold, tuned, repaired };
}

function availableRouteStops(run, index) {
  if (index === 0) {
    const canUpgrade = run.lv.anillo < G.CFG.lvlMax && run.gold >= G.upgradeCost(run, 'anillo');
    const stops = [];
    if (canUpgrade) stops.push('workshop');
    if (run.gold >= WAGER.stake) stops.push('wager');
    if (!canUpgrade) stops.push('repair'); // free emergency node exposed by the prototype
    return stops;
  }
  return ['tune', 'repair']; // exclusive one-duel route events, independent of the normal shop
}

function campaign(seed, kit, policy = { first: 'workshop', second: 'repair' }) {
  const run = G.createRun({ seed, kit });
  const counts = { districts: 0, upgrades: 0, wagers: 0, repairs: 0, tunes: 0, softlocks: 0 };
  while (!run.over) {
    assert.strictEqual(run.next.idx, 0, 'each district starts at its first mandatory duel');
    if (run.shop) shopListo(run);
    const firstStops = availableRouteStops(run, 0);
    if (!firstStops.length) { counts.softlocks++; break; }
    let repairFirst = false, wagerFirst = false;
    if (policy.first === 'wager' && firstStops.includes('wager')) {
      recordWagerGold(run, -WAGER.stake, run.stage);
      const baseGoal = run.next.goal;
      run.next.goal = Math.round(baseGoal * WAGER.goal);
      assert.strictEqual(run.next.goal, Math.round(baseGoal * WAGER.goal));
      wagerFirst = true;
      counts.wagers++;
    } else if ((policy.first === 'workshop' || !firstStops.includes('wager')) && firstStops.includes('workshop')) {
      if (!G.upgrade(run, 'anillo')) { counts.softlocks++; break; }
      counts.upgrades++;
    } else if (firstStops.includes('repair')) { repairFirst = true; counts.repairs++; }
    else { counts.softlocks++; break; }

    const first = play(run, repairFirst);
    assert.strictEqual(run.ledger.in - run.ledger.out, run.gold);
    if (!first.res.win) break;
    if (wagerFirst) recordWagerGold(run, WAGER.reward, first.d.info.stage);
    shopListo(run);

    const secondStops = availableRouteStops(run, 1);
    if (!secondStops.length) { counts.softlocks++; break; }
    const tuneSecond = policy.second === 'tune' && secondStops.includes('tune');
    const repairSecond = policy.second === 'repair' && secondStops.includes('repair');
    if (!tuneSecond && !repairSecond) { counts.softlocks++; break; }
    if (tuneSecond) counts.tunes++;
    if (repairSecond) counts.repairs++;
    const second = play(run, repairSecond, tuneSecond);
    assert.strictEqual(run.ledger.in - run.ledger.out, run.gold);
    if (!second.res.win) break;
    shopListo(run);
    assert.strictEqual(run.next.idx, 2, 'boss is reached only after both regular duels');

    const boss = G.simulate(run, undefined, 0.87);
    assert(boss.info.boss && boss.info.idx === 2);
    const result = G.finishDuel(run, boss);
    assert.strictEqual(run.ledger.in - run.ledger.out, run.gold);
    if (!result.win) break;
    if (run.loot) G.takeLoot(run, 0);
    counts.districts++;
    if (!run.over) {
      assert.strictEqual(run.stage % 3, 0);
      assert(G.isValidRunState(run), 'route campaign produced invalid save seed=' + seed + ' kit=' + kit + ' run=' + JSON.stringify(run));
    }
  }
  return { won: run.won, stage: run.stage, gold: run.gold, ...counts };
}

{
  const run = G.createRun({ seed: 99, kit: 'clasica' });
  const openingGold = run.gold;
  recordWagerGold(run, -WAGER.stake, 0);
  assert.strictEqual(run.gold, openingGold - 4, 'losing the bet forfeits the 4 ◈ stake');
  assert.strictEqual(run.ledger.in - run.ledger.out, run.gold, 'stake is captured in the real run ledger');
  recordWagerGold(run, WAGER.reward, 0);
  assert.strictEqual(run.gold, openingGold + 2, 'a win returns 6 ◈ after risking 4 ◈');
  assert.strictEqual(run.ledger.in - run.ledger.out, run.gold, 'wager payout reconciles with the real run ledger');
  assert(G.isValidRunState(run), 'a run remains resumable after the wager ledger entries');
}

{
  const broke = G.createRun({ seed: 77, kit: 'clasica' });
  recordWagerGold(broke, -broke.gold, broke.stage);
  assert.deepStrictEqual(availableRouteStops(broke, 0), ['repair'], 'zero-gold first stop must expose emergency repair');
  G.makeShop(broke);
  assert.deepStrictEqual(availableRouteStops(broke, 1), ['tune', 'repair'], 'second stop always offers two no-cost temporary events');
  assert(G.isValidRunState(broke), 'zero-gold fallback state remains valid and resumable');
}

const cases = [
  ['workshop', 'tune'], ['workshop', 'repair'],
  ['wager', 'tune'], ['wager', 'repair'], 
];
const results = {};
for (const [firstStop, secondStop] of cases) {
  let clear = 0, tuned = 0, repaired = 0, endGold = 0;
  const losses = [0, 0, 0];
  const kits = {};
  for (const kit of KITS) {
    let kitClear = 0, kitGold = 0;
    for (let seed = 1; seed <= SEEDS; seed++) {
      const r = route(seed, kit, firstStop, secondStop);
      clear += r.cleared ? 1 : 0;
      kitClear += r.cleared ? 1 : 0;
      tuned += r.tuned ? 1 : 0; repaired += r.repaired ? 1 : 0;
      endGold += r.gold;
      kitGold += r.gold;
      if (r.lostAt) losses[r.lostAt - 1]++;
    }
    kits[kit] = { clears: kitClear + '/' + SEEDS, meanEndingGold: +(kitGold / SEEDS).toFixed(1) };
  }
  results[firstStop + '/' + secondStop] = {
    clears: clear + '/' + (SEEDS * KITS.length), lossesByDuel: losses,
    tuneUps: tuned + '/' + (SEEDS * KITS.length), repairs: repaired + '/' + (SEEDS * KITS.length),
    meanEndingGold: +(endGold / (SEEDS * KITS.length)).toFixed(1), kits,
  };
}
const campaignResults = {};
const POLICIES = [
  { first: 'workshop', second: 'repair' },
  { first: 'workshop', second: 'tune' },
  { first: 'wager', second: 'repair' },
  { first: 'wager', second: 'tune' },
];
for (const kit of KITS) {
  const routePolicies = {};
  for (const policy of POLICIES) {
    let wins = 0, softlocks = 0, reached = 0, gold = 0, districts = 0;
    const actions = { upgrades: 0, wagers: 0, repairs: 0, tunes: 0 };
    for (let seed = 1; seed <= SEEDS; seed++) {
      const r = campaign(seed, kit, policy);
      wins += r.won ? 1 : 0;
      softlocks += r.softlocks;
      reached += r.stage;
      gold += r.gold;
      districts += r.districts;
      for (const key of Object.keys(actions)) actions[key] += r[key];
    }
    assert.strictEqual(softlocks, 0, kit + ' ' + policy.first + '/' + policy.second + ' policy must preserve a route stop');
    routePolicies[policy.first + '/' + policy.second] = {
      wins: wins + '/' + SEEDS, meanStage: +(reached / SEEDS).toFixed(1),
      meanEndingGold: +(gold / SEEDS).toFixed(1), districtBossesCleared: districts, softlocks, actions,
    };
  }
  let baselineWins = 0, baselineStage = 0, baselineGold = 0;
  for (let seed = 1; seed <= SEEDS; seed++) {
    const baseline = playRun({ shop: shopListo, loot: BASELINE_LOOT, power: 0.87, kit }, seed).run;
    baselineWins += baseline.won ? 1 : 0;
    baselineStage += baseline.stage;
    baselineGold += baseline.gold;
  }
  campaignResults[kit] = {
    routePolicies,
    fullShopReferenceBot: { wins: baselineWins + '/' + SEEDS, meanStage: +(baselineStage / SEEDS).toFixed(1), meanEndingGold: +(baselineGold / SEEDS).toFixed(1) },
  };
}
console.log('Route-map district experiment (50 seeds × 3 kits per branch; bots only):');
console.log(JSON.stringify(results, null, 2));
console.log('Full-campaign policy sweep: 4 route strategies vs a standard full-shop reference on identical seeds (50/kit; bots, not human difficulty):');
console.log(JSON.stringify(campaignResults, null, 2));

//! A decision table for the offline Moonspire replay. Rebuild the same
//! season for each cell so a gift never leaks across comparisons.
use realm::catalog::{self, Building as Kind, Goods, SPIRE_STAGES};
use realm::rows::{Building, Stock};
use realm::rules::{self, Refusal};
use realm::store::{Mem, Table};

fn advance(db: &mut Mem, seconds: i64) {
    db.advance(db.clock + seconds, |db, timer| rules::fire(db, timer));
}

fn balance(db: &Mem, player: u64) -> Goods {
    let id = rules::city_of(db, player).unwrap().id;
    rules::goods(&rules::grown(&Table::<Stock>::get(db, id).unwrap(), db.clock))
}

fn scenario(stage: u32, action: &str) {
    let mut db = Mem::new(3_000_000, 5);
    rules::open(&mut db, 7, 1, 48);
    let [builder, ally, outsider] = ["Ada", "Bryn", "Cole"].map(|name| {
        let player = db.call(|db| rules::join(db, name)).unwrap().id;
        let city = rules::city_of(&db, player).unwrap().id;
        db.insert(Building {
            id: 0,
            city,
            kind: Kind::Embassy as u8,
            level: 1,
        });
        let mut stock = Table::<Stock>::get(&db, city).unwrap();
        (stock.grain, stock.timber, stock.stone, stock.moonsalt) = (90_000_000, 90_000_000, 90_000_000, 9_000_000);
        stock.holds = u64::MAX / 4;
        db.update(stock);
        player
    });
    let id = db
        .call(|db| rules::found_alliance(db, builder, "Keepers of the Mere", "MERE"))
        .unwrap()
        .id;
    db.call(|db| rules::join_alliance(db, ally, id)).unwrap();
    advance(&mut db, 30);
    for prior in 1..stage {
        db.call(|db| rules::give_to_spire(db, builder, catalog::spire_cost(prior)))
            .unwrap();
        advance(&mut db, catalog::spire_seconds(prior));
    }
    assert_eq!(rules::spire_of(&db, id).stage, stage - 1);
    let cost = catalog::spire_cost(stage);
    let before = balance(&db, builder).plus(balance(&db, ally));
    let bystander = balance(&db, outsider);
    assert_eq!(
        db.call(|db| rules::give_to_spire(db, outsider, cost)),
        Err(Refusal::NotAllied)
    );
    assert_eq!(balance(&db, outsider), bystander);

    let bulk = Goods { moonsalt: 0, ..cost };
    let first = if action == "full" { cost } else { bulk };
    db.call(|db| rules::give_to_spire(db, builder, first)).unwrap();
    let salt = match action {
        "split" => cost.moonsalt,
        "short" => cost.moonsalt.saturating_sub(1),
        _ => 0,
    };
    if salt > 0 {
        assert_eq!(rules::spire_of(&db, id).rises_at, 0);
        db.call(|db| rules::give_to_spire(db, ally, Goods::of(0, 0, 0, salt)))
            .unwrap();
    }
    let debited = before.minus(balance(&db, builder).plus(balance(&db, ally))).parts();
    let timers = db
        .timers
        .values()
        .filter(|t| t.kind == rules::TIMER_SPIRE && t.subject == id)
        .count();
    let seconds = catalog::spire_seconds(stage);
    advance(&mut db, seconds - 1);
    assert_eq!(rules::spire_of(&db, id).stage, stage - 1);
    advance(&mut db, 1);
    let raised = rules::spire_of(&db, id).stage == stage;
    let victory = rules::season_now(&db).victor == id;
    let builder_boost = rules::spire_boost(&db, builder);
    let ally_boost = rules::spire_boost(&db, ally);
    let outsider_boost = rules::spire_boost(&db, outsider);
    println!(
        concat!(
            "{{\"stage\":{},\"action\":\"{}\",\"cost\":{:?},\"debited\":{:?},",
            "\"raised\":{},\"timers\":{},\"seconds\":{},\"victory\":{},",
            "\"builderBoost\":{},\"allyBoost\":{},\"outsiderBoost\":{}}}"
        ),
        stage,
        action,
        cost.parts(),
        debited,
        raised,
        timers,
        seconds,
        victory,
        builder_boost,
        ally_boost,
        outsider_boost
    );
}

fn main() {
    for stage in 1..=SPIRE_STAGES {
        for action in ["full", "split", "bulk", "short"] {
            scenario(stage, action);
        }
    }
}

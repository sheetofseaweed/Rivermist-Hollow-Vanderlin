// Spell slot casting. A null tier means no cast in progress; zero is a real Minor cast.
#define SPELL_SLOT_MINOR 0
#define SPELL_SLOT_MIN 1
#define SPELL_SLOT_MAX 5
/// Highest class level; slot rows and feature pools are sized by levels 0 to this.
#define CLASS_LEVEL_MAX 12
/// Class level at which channel pools and Rage gain a second charge.
#define CLASS_LEVEL_SECOND_CHARGE 7
/// Class level at which Rage gains a third charge.
#define CLASS_LEVEL_THIRD_CHARGE 9
/// Class level from which Bardic Inspiration also returns on a short rest.
#define CLASS_LEVEL_BARDIC_SHORT_REST 5
/// Shared recovery after a cantrip or a Minor form: no other spell of the caster goes off sooner.
#define SPELL_RECOVERY_MINOR (2 SECONDS)
/// Shared recovery after any other spell with a slot level.
#define SPELL_RECOVERY_SLOT (3 SECONDS)
/// Charge time added for each slot level above the first, as a share of the spell's own time.
#define SPELL_CHARGE_LEVEL_STEP 0.2
/// Highest charge multiplier for a pact caster, whose slots all share one level.
#define SPELL_CHARGE_PACT_CAP 1.5
/// Brute or burn damage to the head, after armour, that forces the roll to hold a slot charge.
#define SPELL_CHARGE_HEAD_HIT 15
/// Own cooldown of a single-target attack spell that a slot paid for.
#define SPELL_ATTACK_COOLDOWN (6 SECONDS)
/// Own cooldown of an area attack spell that a slot paid for.
#define SPELL_AREA_ATTACK_COOLDOWN (10 SECONDS)
/// Stamina a Minor cast costs; a normal body holds about 150.
#define SPELL_MINOR_COST_DEFAULT 4
/// Stamina cost of a combat cantrip; utility cantrips cost less.
#define SPELL_CANTRIP_COST 3
#define SPELL_UTILITY_CANTRIP_COST 1
/// Mana-typed spells pay their cost as stamina, the same as stamina-typed ones.
#define SPELL_PAYS_STAMINA(cost_type) ((cost_type) == SPELL_STAMINA || (cost_type) == SPELL_MANA)
/// Stamina cost multiplier while the noc_wisdom world trait is active.
#define SPELL_BOON_COST_MULTIPLIER 0.8
/// What one slot level counts for in casting practice and the round's magic tally.
#define SPELL_SLOT_LEVEL_WEIGHT 10

// Casting stat: the class stat's modifier is half the points above or below ten.
#define CASTING_MODIFIER_MIN -4
#define CASTING_MODIFIER_MAX 5
/// Spell power each modifier point adds or removes.
#define CASTING_STAT_POWER_STEP 0.05
/// Lay on Hands pool points each modifier point adds or removes.
#define LAY_ON_HANDS_POOL_PER_MODIFIER 10

// Caster archetypes pick the slot ladder a job follows.
#define CASTER_FULL "full"
#define CASTER_HALF "half"
#define CASTER_THIRD "third"
#define CASTER_PACT "pact"
/// Non-casters that only carry rest-gated class features.
#define CASTER_NONE "none"

// Spell traditions: a caster learns its own for points, others only through a guide.
#define TRADITION_ARCANE "arcane"
#define TRADITION_DIVINE "divine"
#define TRADITION_PRIMAL "primal"
#define TRADITION_OCCULT "occult"
/// Point multiplier for a spell outside the learner's tradition.
#define TRADITION_OUTSIDE_COST 2

/// Most technique points a caster gains from everything but casting ranks and class levels.
#define BONUS_TECHNIQUE_CAP 4
/// Casting milestones, in times the caster's slot pool: slot levels cast that pay each one.
#define CASTING_MILESTONE_POOLS list(2, 5, 9)

#define SHORT_REST_BASE_CHARGES 2
#define SHORT_REST_ADVANCED_CHARGES 3
#define SHORT_REST_DURATION (30 SECONDS)
/// Length of a short rest that begins under a safe roof.
#define SHORT_REST_DURATION_SHELTER (15 SECONDS)
// Rest tiers: what the comforts are worth together, up to three.
#define REST_TIER_ROUGH 0
#define REST_TIER_PLAIN 1
#define REST_TIER_GOOD 2
#define REST_TIER_FINE 3
/// Slot levels that a potion returns at once, and that every long rest returns before its share.
#define SHORT_REST_BUDGET 8
// Slot levels a short rest returns by its tier.
#define SHORT_REST_BUDGET_ROUGH 8
#define SHORT_REST_BUDGET_PLAIN 9
#define SHORT_REST_BUDGET_GOOD 10
#define SHORT_REST_BUDGET_FINE 12
/// Share of the body's maximum energy that a good or fine rest restores.
#define REST_ENERGY_SHARE (1 / 3)
// Comforts of a short rest, in the order they are counted and named.
#define REST_COMFORT_SHELTER "shelter"
#define REST_COMFORT_WARMTH "warmth"
#define REST_COMFORT_REFRESHMENT "refreshment"
#define REST_COMFORT_COMPANY "company"
#define REST_COMFORT_MUSIC "music"
#define REST_COMFORT_SEAT "seat"
/// Comforts that a safe roof counts for; any other comfort counts for one.
#define REST_SHELTER_WORTH 2
/// Time before a rest within which a meal or a drink still refreshes it.
#define REST_REFRESHMENT_MEMORY (5 MINUTES)
/// Tiles within which a lit fire warms a resting body.
#define REST_WARMTH_RANGE 3
/// Tiles within which another's talk is company for a resting body.
#define REST_COMPANY_RANGE 3
/// Tiles within which played music reaches a body, as for the music mood.
#define REST_MUSIC_RANGE 7
/// How often a rest looks again for fires, music and new company.
#define REST_COMFORT_INTERVAL (1 SECONDS)
/// Sent to a carbon after it swallows from a holder: (list/amounts by reagent path, atom/vessel).
#define COMSIG_CARBON_SWALLOWED "carbon_swallowed"
/// A rest surface at least this comfortable counts as a bed for the long rest.
#define LONG_REST_BED_QUALITY 0.75
/// Share of what is still spent that a long rest adds with only food or only a bed.
#define LONG_REST_POOR_SHARE 0.5
/// Share of held slot levels a caster must spend to grow weary and earn a long rest.
#define LONG_REST_WEARY_SHARE 0.5
/// Time after a long rest before weariness can earn another.
#define LONG_REST_WEARY_GAP (15 MINUTES)
/// Time a pact caster waits after a plain rest; a better rest shortens the wait.
#define PACT_REST_COOLDOWN (15 MINUTES)
#define PACT_REST_COOLDOWN_ROUGH (18 MINUTES)
#define PACT_REST_COOLDOWN_GOOD (12 MINUTES)
#define PACT_REST_COOLDOWN_FINE (10 MINUTES)
/// Longest a spell may leave a creature helpless, whatever the slot or metamagic.
#define SPELL_CONTROL_CAP (5 SECONDS)
/// Paralysis from a spell's shock when the constitution roll fails.
#define SPELL_SHOCK_STUN (3 SECONDS)
/// Time after that paralysis during which another shock cannot paralyse.
#define SPELL_SHOCK_WARD (12 SECONDS)

// Rest kinds; also the refill trigger of class features.
#define REST_SHORT (1<<0)
#define REST_LONG (1<<1)

// Why a concentration effect ended.
#define CONCENTRATION_REPLACED "replaced"
#define CONCENTRATION_WOUNDED "wounded"
#define CONCENTRATION_DEATH "death"
#define CONCENTRATION_DISMISSED "dismissed"
/// Concentration broken by a psychic spell that shook the mind.
#define CONCENTRATION_SHAKEN "shaken"

/// A wound tests held charges and concentration.
#define CHARGE_BREAK_WOUND "wound"
/// A hard blow to the head tests held charges only.
#define CHARGE_BREAK_HEAD_BLOW "head_blow"
/// A psychic spell that shook the mind tests held charges and concentration.
#define CHARGE_BREAK_MIND_SHAKEN "mind_shaken"
/// A jolt of lightning tests held charges and concentration.
#define CHARGE_BREAK_JOLT "jolt"

// Class feature ids stored on /datum/spell_slots.
#define FEATURE_ARCANE_RECOVERY "arcane_recovery"
#define FEATURE_CHANNEL_DIVINITY "channel_divinity"
#define FEATURE_CHANNEL_OATH "channel_oath"
#define FEATURE_LAY_ON_HANDS "lay_on_hands"
#define FEATURE_WILD_SHAPE "wild_shape"
#define FEATURE_SORCERY_POINTS "sorcery_points"
#define FEATURE_BARDIC_INSPIRATION "bardic_inspiration"
#define FEATURE_RAGE "rage"
#define FEATURE_KI "ki"
#define FEATURE_HUNTERS_MARK "hunters_mark"
#define FEATURE_ACTION_SURGE "action_surge"
#define FEATURE_DIVINE_SMITE "divine_smite"
/// Wild Shape charges per short rest.
#define WILD_SHAPE_CHARGES 2
/// Rage charges before the Expert and Master bonuses.
#define RAGE_CHARGES_BASE 2
/// Extra short-rest budget levels from a bard's Song of Rest.
#define SONG_OF_REST_BONUS 2

// Sorcerer metamagic: armed on the slot datum, paid in sorcery points when a cast uses it.
#define METAMAGIC_QUICKENED "quickened"
#define METAMAGIC_TWINNED "twinned"
#define METAMAGIC_EXTENDED "extended"
#define METAMAGIC_DISTANT "distant"
#define METAMAGIC_SUBTLE "subtle"
#define METAMAGIC_QUICKENED_COST 3
#define METAMAGIC_EXTENDED_COST 1
#define METAMAGIC_DISTANT_COST 1
#define METAMAGIC_SUBTLE_COST 1
/// Sorcery points to create a slot of level 1 to 5.
#define SORCERY_SLOT_COSTS list(2, 3, 5, 6, 7)
/// Window for the free second cast of a twinned spell.
#define TWINNED_CAST_WINDOW (10 SECONDS)

// Upcasting: each slot level above the spell's own level adds these fractions.
#define UPCAST_MAGNITUDE_STEP 0.25
#define UPCAST_DURATION_STEP 0.5
/// Form mastery points the completed Rituos grants a slot caster.
#define RITUOS_FORM_POINTS 3
/// Lay on Hands pool per holy rank, in hit points.
#define LAY_ON_HANDS_POOL_PER_RANK 10
/// Pool points a Lay on Hands cleanse of toxins costs.
#define LAY_ON_HANDS_CLEANSE_COST 5
/// Vow of Enmity penalty on the marked foe's dodge and parry rolls against the paladin.
#define VOW_OF_ENMITY_PENALTY -2
/// Conquering Presence reach in tiles and fright length.
#define CONQUERING_PRESENCE_RANGE 3
#define CONQUERING_PRESENCE_DURATION 10 SECONDS
/// Undying Sentinel mend per holy rank.
#define UNDYING_SENTINEL_HEAL_PER_RANK 10
/// Divine Smite holy fire per slot level.
#define DIVINE_SMITE_DAMAGE_PER_LEVEL 15
/// Free plain smites a paladin holds; a short rest returns them.
#define DIVINE_SMITE_CHARGES 4
/// Hunter's Mark length before upcasting, and the extra brute each of the hunter's hits deals.
#define HUNTERS_MARK_DURATION (3 MINUTES)
#define HUNTERS_MARK_BONUS_DAMAGE 5
/// Preserve Life mend per holy rank, per ally.
#define PRESERVE_LIFE_HEAL_PER_RANK 5

#define RIGHT_X_TIER_1 150
#define RIGHT_X_TIER_2 RIGHT_X_TIER_1 + 50
#define RIGHT_X_TIER_3 RIGHT_X_TIER_2 + 90
#define RIGHT_Y_RIGHT 50
#define RIGHT_Y_LEFT -50

#define DOWN_Y_TIER_1 -150
#define DOWN_X_RIGHT 50
#define DOWN_X_LEFT -50
#define DOWN_Y_TIER_2 DOWN_Y_TIER_1 -50
#define DOWN_Y_TIER_3 DOWN_Y_TIER_2 -90

#define LEFT_X_TIER_1 -150
#define LEFT_X_TIER_2 LEFT_X_TIER_1 - 50
#define LEFT_X_TIER_3 LEFT_X_TIER_1 - 90
#define LEFT_Y_RIGHT 50
#define LEFT_Y_LEFT -50

#define UP_Y_TIER_1 150
#define UP_Y_TIER_2 UP_Y_TIER_1 + 50
#define UP_Y_TIER_3 UP_Y_TIER_2 + 90
#define UP_X_RIGHT 50
#define UP_X_LEFT -50

/// Tasks a god asks for each technique point, and the most points tasks give one caster.
#define FAITH_TASKS_PER_TECHNIQUE 3
#define FAITH_TECHNIQUE_LIMIT 2
/// Least time between two tasks, or two of a druid's acts for the land, that count toward a point.
#define FAITH_TASK_WAIT (10 MINUTES)
/// Acts of tending the land that a primal caster without devotion counts in place of tasks.
#define LAND_SERVICE_SIGNALS list(COMSIG_SOIL_BLESSED, COMSIG_PLANT_TENDED, COMSIG_PLANT_HARVESTED)
/// Rank in the own casting skill a caster needs to sell lessons.
#define TUITION_TUTOR_RANK SKILL_RANK_MASTER
/// Paid lessons one caster can take, and the amna the first and every later one costs.
#define TUITION_LESSON_LIMIT 2
#define TUITION_PRICE_FIRST 100
#define TUITION_PRICE_REPEAT 250
/// How long a paid lesson runs, and how long the offer waits for an answer.
#define TUITION_LESSON_TIME (20 SECONDS)
#define TUITION_OFFER_TIME (30 SECONDS)

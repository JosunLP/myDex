/// Schema of the SQLite catalog pack. Written by the pipeline and only read by
/// the app. Changes bump [catalogSchemaVersion].
library;

const catalogSchemaVersion = 8;

/// Learn method codes in the `learnset` table.
abstract final class LearnMethodCode {
  static const levelUp = 1;
  static const egg = 2;
  static const tutor = 3;
  static const machine = 4;
}

const catalogSchemaSql = [
  '''CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)''',
  '''CREATE TABLE ruleset(
    id TEXT PRIMARY KEY, generation INTEGER NOT NULL, type_chart_era TEXT NOT NULL,
    stat_formula TEXT NOT NULL, party_size INTEGER NOT NULL,
    has_abilities INTEGER NOT NULL, has_held_items INTEGER NOT NULL,
    has_natures INTEGER NOT NULL, unified_special INTEGER NOT NULL,
    has_breeding INTEGER NOT NULL)''',
  '''CREATE TABLE version_group(
    rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE, generation INTEGER NOT NULL,
    ruleset TEXT NOT NULL REFERENCES ruleset(id), sort INTEGER NOT NULL,
    has_data INTEGER NOT NULL)''',
  // base: for expansions the version of the base game.
  '''CREATE TABLE version(
    rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    version_group INTEGER NOT NULL REFERENCES version_group(rid),
    base INTEGER)''',
  // gender_rate: chance of being female in eighths, -1 = genderless;
  // experience: points needed for level 100.
  '''CREATE TABLE species(
    rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE, national INTEGER NOT NULL,
    generation INTEGER NOT NULL, hatchable INTEGER NOT NULL,
    mythical INTEGER NOT NULL, legendary INTEGER NOT NULL,
    gender_rate INTEGER, capture_rate INTEGER, base_friendship INTEGER,
    hatch_cycles INTEGER, experience INTEGER)''',
  '''CREATE TABLE egg_group(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE)''',
  '''CREATE TABLE species_egg_group(species INTEGER NOT NULL,
    egg_group INTEGER NOT NULL, PRIMARY KEY(species, egg_group)) WITHOUT ROWID''',
  // height in decimetres, weight in hectograms; ev_*: effort yield.
  '''CREATE TABLE form(
    rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    species INTEGER NOT NULL REFERENCES species(rid), is_default INTEGER NOT NULL,
    own_name INTEGER NOT NULL, battle_only INTEGER NOT NULL, sort INTEGER NOT NULL,
    height INTEGER, weight INTEGER,
    ev_hp INTEGER NOT NULL, ev_atk INTEGER NOT NULL, ev_def INTEGER NOT NULL,
    ev_spa INTEGER NOT NULL, ev_spd INTEGER NOT NULL, ev_spe INTEGER NOT NULL)''',
  '''CREATE TABLE ability(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    generation INTEGER NOT NULL)''',
  // pocket: bag pocket in the source; generations: bit mask (bit n = Gen n).
  '''CREATE TABLE item(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    pocket TEXT, generations INTEGER NOT NULL, category TEXT)''',
  // Prices in Pokémon Dollars; buy = NULL: not for sale.
  '''CREATE TABLE item_price(item INTEGER NOT NULL, version_group INTEGER NOT NULL,
    buy INTEGER, sell INTEGER, PRIMARY KEY(item, version_group)) WITHOUT ROWID''',
  // Items wild Pokémon hold; chance in percent.
  '''CREATE TABLE held_item(form INTEGER NOT NULL, version INTEGER NOT NULL,
    item INTEGER NOT NULL, chance INTEGER NOT NULL,
    PRIMARY KEY(form, version, item)) WITHOUT ROWID''',
  '''CREATE INDEX held_item_item ON held_item(item, version)''',
  // What turns a Pokémon into a form (Mega Stone, ability, move …).
  '''CREATE TABLE form_trigger(form INTEGER NOT NULL, trigger TEXT NOT NULL,
    item INTEGER, ability INTEGER, move INTEGER)''',
  '''CREATE TABLE nature(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    increased TEXT, decreased TEXT)''',
  '''CREATE TABLE move(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    generation INTEGER NOT NULL)''',
  '''CREATE TABLE region(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE)''',
  '''CREATE TABLE location(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    region INTEGER)''',
  '''CREATE TABLE location_area(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    location INTEGER NOT NULL REFERENCES location(rid))''',
  '''CREATE TABLE encounter_method(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    sort INTEGER NOT NULL)''',
  '''CREATE TABLE encounter_condition(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE)''',
  // Encounters, aggregated per form, version, area, method and conditions.
  '''CREATE TABLE encounter(
    form INTEGER NOT NULL, version INTEGER NOT NULL, area INTEGER NOT NULL,
    method INTEGER NOT NULL, min_level INTEGER NOT NULL, max_level INTEGER NOT NULL,
    chance INTEGER NOT NULL, conditions TEXT NOT NULL,
    PRIMARY KEY(form, version, area, method, conditions)) WITHOUT ROWID''',
  '''CREATE INDEX encounter_place ON encounter(version, area)''',
  // Multilingual names of all entities.
  '''CREATE TABLE name(kind TEXT NOT NULL, ref INTEGER NOT NULL, lang TEXT NOT NULL,
    text TEXT NOT NULL, PRIMARY KEY(kind, ref, lang)) WITHOUT ROWID''',
  // Properties of a form per version group.
  '''CREATE TABLE form_profile(
    form INTEGER NOT NULL, version_group INTEGER NOT NULL, availability TEXT NOT NULL,
    type1 TEXT, type2 TEXT,
    hp INTEGER, atk INTEGER, def INTEGER, spa INTEGER, spd INTEGER, spe INTEGER,
    special INTEGER, ability1 INTEGER, ability2 INTEGER, ability_hidden INTEGER,
    PRIMARY KEY(form, version_group)) WITHOUT ROWID''',
  '''CREATE TABLE move_profile(
    move INTEGER NOT NULL, version_group INTEGER NOT NULL, availability TEXT NOT NULL,
    type TEXT NOT NULL, damage_class TEXT NOT NULL, power INTEGER, accuracy INTEGER,
    pp INTEGER, priority INTEGER NOT NULL,
    PRIMARY KEY(move, version_group)) WITHOUT ROWID''',
  // How a move works in the newest games. flags = NULL and effect columns =
  // NULL: not in the source. Percentages; drain/healing negative = recoil.
  '''CREATE TABLE move_mechanics(
    move INTEGER PRIMARY KEY, target TEXT, flags TEXT, has_effect INTEGER NOT NULL,
    min_hits INTEGER, max_hits INTEGER, min_turns INTEGER, max_turns INTEGER,
    drain INTEGER NOT NULL, healing INTEGER NOT NULL, crit_stage INTEGER NOT NULL,
    ailment TEXT, ailment_chance INTEGER NOT NULL, flinch_chance INTEGER NOT NULL,
    stat_chance INTEGER NOT NULL, stat_changes TEXT NOT NULL)''',
  '''CREATE TABLE learnset(
    form INTEGER NOT NULL, version_group INTEGER NOT NULL, method INTEGER NOT NULL,
    move INTEGER NOT NULL, level INTEGER NOT NULL, method_key TEXT,
    PRIMARY KEY(form, version_group, method, move, level)) WITHOUT ROWID''',
  // "Who learns this move" without scanning every learnset.
  '''CREATE INDEX learnset_move ON learnset(move, version_group)''',
  '''CREATE TABLE machine(version_group INTEGER NOT NULL, move INTEGER NOT NULL,
    item INTEGER NOT NULL, PRIMARY KEY(version_group, move, item)) WITHOUT ROWID''',
  '''CREATE TABLE evolution(
    from_form INTEGER NOT NULL, to_form INTEGER NOT NULL, condition TEXT NOT NULL,
    version_groups TEXT NOT NULL)''',
  '''CREATE TABLE coverage(version_group INTEGER PRIMARY KEY, forms_confirmed INTEGER NOT NULL,
    forms_unavailable INTEGER NOT NULL, forms_gaps INTEGER NOT NULL,
    learnset_entries INTEGER NOT NULL, encounter_entries INTEGER NOT NULL,
    dex_texts INTEGER NOT NULL)''',
  // Regional Pokédexes (ADR 0017). `pokedex_version_group` lists the Pokédexes
  // of a version group in display order; expansions list their own first,
  // then those of the base game.
  '''CREATE TABLE pokedex(rid INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE,
    region INTEGER)''',
  '''CREATE TABLE pokedex_version_group(version_group INTEGER NOT NULL,
    pokedex INTEGER NOT NULL, sort INTEGER NOT NULL,
    PRIMARY KEY(version_group, pokedex)) WITHOUT ROWID''',
  '''CREATE TABLE pokedex_entry(pokedex INTEGER NOT NULL, species INTEGER NOT NULL,
    number INTEGER NOT NULL, PRIMARY KEY(pokedex, species)) WITHOUT ROWID''',
  // In-game texts (ADR 0021): Pokédex entries per version, descriptions of
  // moves and abilities per version group. Equal wordings share one row.
  '''CREATE TABLE game_text(rid INTEGER PRIMARY KEY, text TEXT NOT NULL)''',
  '''CREATE TABLE dex_entry(species INTEGER NOT NULL, version INTEGER NOT NULL,
    lang TEXT NOT NULL, text INTEGER NOT NULL,
    PRIMARY KEY(species, version, lang)) WITHOUT ROWID''',
  // Entries of alternate forms with a text of their own.
  '''CREATE TABLE form_dex_entry(form INTEGER NOT NULL, version INTEGER NOT NULL,
    lang TEXT NOT NULL, text INTEGER NOT NULL,
    PRIMARY KEY(form, version, lang)) WITHOUT ROWID''',
  '''CREATE TABLE description(kind TEXT NOT NULL, ref INTEGER NOT NULL,
    version_group INTEGER NOT NULL, lang TEXT NOT NULL, text INTEGER NOT NULL,
    PRIMARY KEY(kind, ref, version_group, lang)) WITHOUT ROWID''',
  // Full-text index over normalized names (all languages).
  '''CREATE VIRTUAL TABLE search USING fts5(
    text, kind UNINDEXED, ref UNINDEXED,
    tokenize = 'unicode61 remove_diacritics 2')''',
];

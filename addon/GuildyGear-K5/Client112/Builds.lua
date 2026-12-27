setfenv(1, GuildyGear.env) -- Popular talent builds of 1.12, for players whose real talents aren't known: { name, the spec it fits, for PvP, points }.
-- The points are digits per tree, in the order of GameData.lua, without the zeros at the end. Raid builds come first.
-- After the class guides of Warcraft Tavern, Wowhead and Icy Veins; tests/builds-test.lua checks that each can be learned.
local _, GG = "GuildyGear-K5", GuildyGear

GG.BUILDS = {
  Warrior = {
    { "Fury", "Fury", false, "30305001302-05050005505010251-" },
    { "2H Fury", nil, false, "30305001332-05053004025010051-" },
    { "Prot", "Protection", false, "05005001-05-50250112530221051" },
    { "Fury Prot", "Fury tank", false, "053050013-05050005505010251-" },
    { "Arms", "Arms", false, "303050213525100001-0505300502-" },
    { "Arms", "Arms", true, "053250013325100001-05050104005-" },
  },
  Paladin = {
    { "Holy", "Holy", false, "05503122521351-503201-5" },
    { "Prot", "Protection", false, "500501-053050335001051-05004" },
    { "Ret", "Retribution", false, "5500011-503-512300512203151" },
    { "Holy", "Holy", true, "05503122521051-5032510003-" },
    { "Reckoning", "Retribution", true, "-0532210303105-0520505122031" },
  },
  Druid = {
    { "Resto", "Restoration", false, "01434033020013--505203105015" },
    { "Swiftmend", nil, false, "0143003002--505403105315051" },
    { "Cat", "Cat", false, "014005301-5500021323202151-05" },
    { "Bear", "Bear", false, "014005001-5050501303022151-05002" },
    { "Moonkin", "Balance", false, "5000503002551351--505303" },
    { "Resto", "Restoration", true, "0142-5002321-055103105315011" },
    { "Feral", "Cat", true, "-500252130322005-05510310501" },
  },
  Shaman = {
    { "Resto", "Restoration", false, "-5-552350513550151" },
    { "Enhance", "Enhancement", false, "05-5005022105023051-052053" },
    { "Ele", "Elemental", false, "550331050002151--50204301005" },
    { "Ele", "Elemental", true, "050331052302151--50105301005" },
    { "Enhance", "Enhancement", true, "05023140203-0525030105003151-" },
  },
  Priest = {
    { "Holy", "Holy", false, "5012301305001-025051031300055-" },
    { "Infusion", nil, false, "505230130505101-0250510313-" },
    { "Shadow", "Shadow", false, "0551001305--5002505101501051" },
    { "Disc", "Holy", true, "500232130515051-2310510303-" },
    { "Shadow", "Shadow", true, "50023213002-2-0502322103511051" },
  },
  Mage = {
    { "Frost", "Frost", false, "230045001003--05350013132301051" },
    { "Arcane", nil, false, "2300052310231531--053500030013" },
    { "Fire", "Fire", false, "230005131002-5052320103003151-003" },
    { "Frost", "Frost", true, "23004500102--05053233102051301" },
    { "PoM Pyro", "Fire", true, "2300250310231531-55522001-" },
  },
  Rogue = {
    { "Swords", "Combat", false, "005323105-0230152020050150231-" },
    { "Daggers", "Daggers", false, "005023104-0053052020550100201-05" },
    { "Seal Fate", nil, false, "30530310504105-023305200001-05" },
    { "Hemo", "Combat", true, "305310125001-3-050253100331121" },
    { "Seal Fate", "Daggers", true, "30530310504105-02301520200501-" },
  },
  Hunter = {
    { "MM", "Marksmanship", false, "5-05251030513051-330220041" },
    { "Survival", nil, false, "050532--3350202510323151" },
    { "BM", nil, false, "5000320151501251-054510005-" },
    { "Scatter", "Marksmanship", true, "-5105103051-035020051032315" },
  },
  Warlock = {
    { "SM/Ruin", "SM/Ruin", false, "5500200512201115--50500051022001" },
    { "DS/Ruin", nil, false, "05002-2050303142001-54500051020001" },
    { "Destro", nil, false, "05002-205-5050005122325151" },
    { "Soul Link", "SM/Ruin", true, "35002005122-2350303102501051-" },
    { "Nightfall", nil, true, "35002004122--5050005122005151" },
  },
}

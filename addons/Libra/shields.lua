--[[
    shields - barriers round you and your party, for the rings (ground.lua). Part of Libra.
      Any buff, ability or spell can have one, and so can being hit. What each looks like is yours to pick: its shape, what it's made of, its colour,
      how it moves and how it ends. libs/_LibraShade11.dll draws them (its `shield`); the surfaces are in rings/shield (mkshield.py made them).
    They only show what the game has told your client: your party's buffs, and what lands on whom.
]]
local I, X, G = ...                                      -- G: rgb, radius(m), themes(), files(q), card(key), norm(name), cap(word)
local U, D = I.U, I.D
local HERE = windower.addon_path:gsub('\\', '/')
local PICS, FIELD = HERE .. 'rings/shield/', HERE .. 'rings/field/'
local res = require('resources')
local SND = (function() local f = loadfile(HERE .. 'sounds.lua'); local ok, m = pcall(f or function() end, I, X); return ok and type(m) == 'table' and m or nil end)()      -- (what they sound like)
do local f = loadfile(HERE .. 'still.lua'); X.still = select(2, pcall(f or function() end, I)) end      -- (petrified monsters stand still)
local M = {group = 'buff', tab = 'look', pages = {}, spage = 'light'}

---- what there is to pick from
M.SHAPES = {{'shell', 'Shell', 'Close round the body, open at the feet'}, {'dome', 'Dome', 'Half a ball over them'}, {'bubble', 'Bubble', 'A whole ball, off the ground'}, {'column', 'Column', 'Straight up, and thinner toward its top'},
    {'plates', 'Shields', 'Shields of light that float round them'}, {'wall', 'Wall', 'On one side only: toward what hit them, or what they face'}, {'cage', 'Ribbons', 'Bands of light that cross over them'}, {'crystal', 'Crystal', 'Six flat sides and a point'},
    {'pyramid', 'Pyramid', 'Four sides that meet over them'}, {'cube', 'Cube', 'A box of light that turns'}, {'hourglass', 'Hourglass', 'Narrow in the middle. With its light sinking, it runs out like one'}, {'tornado', 'Whirlwind', 'It sways as it turns'}, {'petals', 'Petals', 'A flower that opens round them'},
    {'helix', 'Helix', 'Bands that wind up around them'}, {'swords', 'Swords', 'Blades of light, points down, that drop in and hang round them'}, {'rings', 'Ball Of Rings', 'Three hoops that turn each their own way'}, {'discs', 'Magic Circles', 'One at the feet, one at the waist, one overhead'},
    {'halo', 'Halo', 'A holographic halo over the head'}, {'wings', 'Wings', 'On their back, slowly beating. They turn with them'}, {'images', 'Shadow Images', 'Copies of the character beside them, gear and all, moving as they do'},
    {'phoenix', 'Phoenix', 'The game\'s own Phoenix. It rises out of the ground beyond them and faces you. In a plain color it glows in that color'}, {'turtle', 'Turtle Shell', 'A shell of light on their back'}, {'dragon', 'Dragon Wings', 'Skin and long bones, slowly beating. They turn with them'},
    {'sils', 'Silhouettes', 'A lighter Shadow Images: only their outline, close behind them, one for each shadow'}, {'aura', 'Shadow Aura', 'Lighter still: a glow along their outline, with one band for each shadow'}, {'clocks', 'Clocks', 'Old clock faces float round them, their hands racing'},
    {'star', 'Star Fort', 'Six points and tall walls'}, {'gem', 'Floating Gem', 'A cut stone, its point just off the ground'}, {'egg', 'Dragon Egg', 'Smooth and closed all round. Best in scales'}, {'crown', 'Crown', 'A crown over their head'},
    {'tower', 'Tower', 'A tower with its battlements'}, {'fountain', 'Fountain', 'Waves of it, rising and falling'}, {'lotus', 'Lotus', 'A great flower they stand in'}, {'planet', 'Planet Rings', 'Wide tilted rings, like Saturn\'s'}, {'spire', 'Spire', 'Twisted up to one point far over them'},
    {'runes', 'Runes', 'Old letters fly round them'}, {'notes', 'Notes', 'Music rises off them'}, {'cards', 'Cards', 'Playing cards turn round them'}, {'dice', 'Dice', 'Dice tumble round them'}, {'hearts', 'Hearts', 'Hearts float up'}, {'leaves', 'Leaves', 'Leaves and feathers drift down'},
    {'snow', 'Snow', 'Big flakes fall round them'}, {'bubbles', 'Bubbles', 'Bubbles rise'}, {'zzz', 'Asleep', 'Z after Z off their head'}, {'skulls', 'Skulls', 'Skulls circle them'}, {'orbs', 'Orbs', 'Glowing orbs circle them'}, {'shooting', 'Shooting Stars', 'Stars race up round them'},
    {'chick', 'Chicks', 'Baby chocobos run round you'}, {'sheep', 'Sheep', 'They leap round and round. Count them'}, {'rabbit', 'Rabbits', 'Off they go'}, {'bat', 'Bats', 'They circle your head'}, {'bomb', 'Bombs', 'Grinning, and a little too close'}, {'tonberry', 'Tonberries', 'Slowly. With their lanterns'}, {'wyvern', 'Wyverns', 'Young ones, on the wing'}, {'pixie', 'Pixies', 'They flutter round you'}, {'moogle', 'Moogles', 'Kupo!'}, {'mandragora', 'Mandragoras', 'They skip round you'}, {'cactuar', 'Sabotenders', 'Running the way only they do'}, {'ghost', 'Ghosts', 'They drift round you'}, {'bee', 'Bees', 'A swarm of them'}, {'porxie', 'Porxies', 'Pigs do fly'}, {'crab', 'Crabs', 'Sideways'}, {'monkey', 'Opo-opos', 'They scamper round you'},
    {'skull', 'Skull', 'The skull of the game\'s own skeletons, afloat in cold fire. Its eyes are lit'}, {'butterfly', 'Soul Butterflies', 'Pale butterflies rise from them'}, {'vulture', 'Vultures', 'Big ones. When they stand still, one pecks now and then'}, {'hound', 'Hounds', 'The undead kind'},
    {'guard', 'Guardian', 'Phoenix, Altana, an avatar ... stays there and leans over them'}, {'toss', 'Mog Bomb', 'A Moogle Henchman turns up, and throws his bomb at them'}, {'pyre', 'Pyreflies', 'Lights that curl away upward, each with a tail'},
    {'sparks', 'Lightning Sparks', 'Sparks crackle all over them, and little bolts jump across. The spell Shock\'s own'}, {'stuns', 'Stun Rings', 'The yellow rings of the spell Stun, turning round them'}, {'torn2', 'Tornado II', 'The game\'s own Tornado II, just as it\'s cast'}, {'murk', 'Blinding Dark', 'What the spell Blind leaves at their eyes: dark orbs, for as long as it lasts'}, {'hold', 'Binding Rings', 'The hold from the game\'s own stories: golden rings turn round them, and burst as it breaks'}, {'circle', 'Binding Circle', 'The one from the Throne Room: a circle of signs under them and violet fire round it. Vines come out of the ground, hold them by the legs, and go along as they move'}, {'numb', 'Numbing Rings', 'The game\'s own, from its stories: two golden rings round them, each its own way, and they burst'}, {'needle', 'Numbing Needle', 'What a numbing needle does: sparks, and yellow bands across each other'}, {'pull', 'Subduction', 'The pull of the blue magic Subduction: dust, light and the air itself go in under them, on and on. It drags a little behind as they move'}, {'jolt', 'Numbing Sparks', 'Sparks and little bolts all over their body, and the yellow bands of a numbing needle'}, {'berg', 'Ice Block', 'A tall block of clear, jagged ice, light wandering through it. However it\'s told to end, it flies apart in big shards, with the blast of Freeze II'}}
local PETS = {chick = true, sheep = true, rabbit = true, bat = true, bomb = true, tonberry = true, wyvern = true, pixie = true, moogle = true, mandragora = true, cactuar = true, ghost = true, bee = true, porxie = true, crab = true, monkey = true, skull = true, butterfly = true, vulture = true, hound = true, toss = true}      -- (the game's own models: they have their own colors)
local FLOATS = {berg = 'Of Them', murk = 'Of Them', hold = 'Rings', circle = 'Of Them', numb = 'Rings', needle = 'Bands', pull = 'Of Them', jolt = 'Sparks', sparks = 'Sparks', stuns = 'Rings', torn2 = 'Of Them', runes = 'Runes', notes = 'Notes', pyre = 'Lights', cards = 'Cards', dice = 'Dice', hearts = 'Hearts', leaves = 'Leaves', snow = 'Flakes', bubbles = 'Bubbles', zzz = 'Of Them', skulls = 'Skulls', orbs = 'Orbs', shooting = 'Stars', clocks = 'Clocks'}
for k in pairs(PETS) do FLOATS[k] = 'Of Them' end
local function tints(shape) return PETS[shape] and shape ~= 'skull' and shape ~= 'butterfly' end      -- (those that can have another color: the other two are lit in theirs)
local LONE = {sparks = 4, jolt = 4, stuns = 3, torn2 = 2, skull = 1, butterfly = 1, vulture = 4, hound = 3}      -- (how many of them suit it)      -- (little things: not made of anything)
M.KINDS = {{'wall', 'Barriers', 'They close round you', {'shell', 'dome', 'bubble', 'column', 'plates', 'wall', 'cage', 'crystal', 'pyramid', 'cube', 'hourglass', 'star', 'gem', 'egg', 'tower', 'fountain', 'lotus', 'spire', 'turtle', 'berg'}},
    {'show', 'Effects', 'Wings, rings, a halo, images of you ...', {'tornado', 'petals', 'helix', 'swords', 'rings', 'discs', 'planet', 'halo', 'crown', 'wings', 'dragon', 'phoenix', 'images', 'sils', 'aura', 'sparks', 'stuns', 'torn2', 'murk', 'hold', 'circle', 'numb', 'needle', 'pull', 'jolt'}},
    {'float', 'Floating', 'Little things that float round you', {'clocks', 'runes', 'notes', 'cards', 'dice', 'hearts', 'leaves', 'snow', 'bubbles', 'zzz', 'skulls', 'orbs', 'shooting', 'pyre'}}, {'pet', 'Creatures', 'Small ones of the game\'s own, running round you', {'chick', 'sheep', 'rabbit', 'bat', 'bomb', 'tonberry', 'wyvern', 'pixie', 'moogle', 'mandragora', 'cactuar', 'ghost', 'bee', 'porxie', 'crab', 'monkey', 'toss'}},
    {'fallen', 'Fallen', 'Made for somebody who\'s down, but anything can have them', {'skull', 'guard', 'butterfly', 'vulture', 'hound'}}}
local PIC = {images = true, sils = true, aura = true}      -- (made from their own picture)
M.ACTS = {{'mimic', 'Mimic You', 'They do just what you do, as you do it'}, {'echo', 'Echo', 'They do what you do, each a moment after the last'}, {'jump', 'Jump', 'One after another, every other time with a spin'},
    {'dance', 'Dance', 'Side to side on the beat, and round'}, {'emote', 'Emotes', 'The emotes you teach them, below'}}
M.EMOTES = {{'dance1', 'Dance 1'}, {'dance2', 'Dance 2'}, {'dance3', 'Dance 3'}, {'dance4', 'Dance 4'}, {'cheer', 'Cheer'}, {'hurray', 'Hurray'}, {'joy', 'Joy'}, {'psych', 'Psych'}, {'clap', 'Clap'}, {'wave', 'Wave'}, {'salute', 'Salute'}, {'laugh', 'Laugh'}}
M.FORMS = {{'side', 'Beside Them', 'To the left and right, as you see it from the camera'}, {'vee', 'V Behind Them', 'Two by two behind them, like Formation\'s V'}, {'front', 'V In Front', 'Two by two, ahead of them'},
    {'trail', 'In A Line Behind', 'One after another'}, {'circle', 'All Round Them', 'One at each corner'}, {'row', 'Shoulder To Shoulder', 'In a row with them, facing as they do'}}
-- what the body itself can turn into: the helper draws each piece of it again, in this
M.BODIES = {{'none', 'None', 'Nothing on the model itself'}, {'stone', 'Stone', 'A statue: cracked stone creeps over them'}, {'ice', 'Ice', 'Frozen through, with a cold shine'}, {'fire', 'Fire', 'Charred, with fire running over them'}, {'bolt', 'Lightning', 'Bolts crawl over them'},
    {'gold', 'Gold', 'Solid polished metal, with a shine going over it'}, {'holo', 'Holo', 'Made of light, in the pattern under Made Of'}, {'shadow', 'Shadow', 'Nearly black, with dark mist in it'}, {'slime', 'Slime', 'Coated, with bubbles running down'}, {'glow', 'Glow', 'Their own colors, lit up and breathing'},
    {'water', 'Water', 'Ripples of light, as under water'}, {'mark', 'Pattern', 'The pattern under Made Of, glowing on their skin'},
    {'static', 'Static', 'A screen with no signal: crackling, and a bolt here and there'}, {'magma', 'Magma', 'Dark rock, with fire in the cracks'}, {'silver', 'Silver', 'Polished steel'}, {'crystal', 'Crystal', 'Cut like a gem'}, {'night', 'Night Sky', 'Stars, and a cloud of them drifting by'}, {'holy', 'Holy Light', 'White and gold, shining'}, {'rainbow', 'Rainbow', 'Every color, always changing'}, {'runes', 'Runes', 'Old letters written on them, glowing'}, {'code', 'Code', 'Green letters rain down over them'}, {'scales', 'Scales', 'A dragon\'s hide'}, {'wood', 'Wood', 'Bark and grain, like a log'}, {'blood', 'Blood', 'It runs down them'}, {'ghostly', 'Negative', 'Light is dark, and dark is light'}, {'glitter', 'Glitter', 'It sparkles all over'}, {'hearts', 'Hearts', 'Pink, with hearts'}, {'gray', 'Colorless', 'All their color is gone'}, {'snow', 'Snow', 'Snowed on'}, {'machine', 'Machine', 'Dark metal, with light running through its lines'}, {'red', 'One Color', 'Red, or the color you pick, with their shape still in it'}}
M.SURFACES = {{'hex', 'Hexagons', 2}, {'glass', 'Glass', 1}, {'stone', 'Stone', 1}, {'scales', 'Scales', 2}, {'runes', 'Runes', 2}, {'water', 'Water', 1}, {'lightning', 'Lightning', 1}, {'flame', 'Flames', 1}, {'feather', 'Feathers', 2}, {'stars', 'Stars', 1},
    {'rose', 'Rose Window', 1}, {'crack', 'Cracked', 1}, {'circuit', 'Circuits', 1}, {'frost', 'Frost', 1}, {'chain', 'Chains', 1}, {'petals', 'Petals', 1}, {'nebula', 'Nebula', 1}, {'gears', 'Gears', 1}, {'vines', 'Vines', 1}, {'diamond', 'Cut Gem', 1}, {'scutes', 'Turtle Plates', 1}}
M.COLORS = {{'blue', 'Blue', {90, 180, 255}}, {'cyan', 'Cyan', {80, 235, 255}}, {'green', 'Green', {95, 255, 140}}, {'gold', 'Gold', {255, 200, 80}}, {'amber', 'Amber', {235, 165, 80}}, {'orange', 'Orange', {255, 130, 50}}, {'red', 'Red', {255, 70, 55}},
    {'pink', 'Pink', {255, 130, 205}}, {'purple', 'Purple', {175, 115, 255}}, {'white', 'White', {235, 240, 255}},
    {'aurora', 'Aurora', {95, 255, 160}, {70, 200, 255}, {180, 120, 255}}, {'sunset', 'Sunset', {255, 190, 80}, {255, 90, 120}, {190, 90, 255}}, {'rainbow', 'Rainbow', {255, 90, 80}, {255, 220, 80}, {90, 255, 130}, {110, 150, 255}}, {'holo', 'Hologram', {80, 235, 255}, {255, 110, 220}}, {'ember', 'Ember', {255, 60, 40}, {255, 140, 40}, {255, 215, 90}}, {'ocean', 'Ocean', {60, 110, 255}, {70, 210, 255}, {110, 255, 210}}, {'elem', 'Its Element'}}
M.MOVES = {{'still', 'Stands Still'}, {'up', 'Flows Up'}, {'round', 'Flows Round'}, {'flicker', 'Flickers'}, {'beat', 'Beats'}}
M.ENDS = {{'shatter', 'Shatters', 1.15}, {'burn', 'Burns Away', 1.1}, {'sink', 'Sinks', 0.6}, {'burst', 'Bursts Outward', 0.7}, {'fade', 'Fades', 0.7}, {'fall', 'Falls In On Itself', 0.6},
    {'rise', 'Rises Away', 0.9}, {'spin', 'Spins Away', 0.8}, {'blink', 'Blinks Out', 0.8}, {'melt', 'Melts', 1.0}}
M.WHO = {{'me', 'You'}, {'party', 'You And Your Party'}, {'all', 'Your Target Too', 'You, your party, and whatever you\'re targeting: monsters too'},
    {'foes', 'Any Monster', 'Every monster near you that has it, targeted or not. None of you'}, {'both', 'All Of Them', 'You, your party, and every monster near you that has it'}}
M.WHEN = {{'faint', 'Stays, Then Faint', 'Bright when it comes up, then it calms down. Bright again when hit, and in its last 10 seconds'}, {'stay', 'Stays Bright', 'All the time it\'s on'}, {'ends', 'Start And End', 'When it comes up, and its last 10 seconds'},
    {'hit', 'When Hit', 'When it comes up, and for a moment each time they\'re hit'}, {'once', 'A Few Seconds', 'Only for as long as Seconds says'}}
-- the avatars that can rise with one: {key, name, what burns round the body (0 fire 1 frost 2 lightning 3 water 4 mist), its colours}
M.AVATARS = {{'phoenix', 'Phoenix', 0, {255, 60, 40}, {255, 140, 40}, {255, 215, 90}}, {'carbuncle', 'Carbuncle', 4, {70, 120, 255}, {90, 255, 200}}, {'fenrir', 'Fenrir', 4, {120, 80, 235}, {210, 200, 255}}, {'ifrit', 'Ifrit', 0, {255, 50, 20}, {255, 180, 60}},
    {'titan', 'Titan', 4, {200, 130, 40}, {255, 220, 130}}, {'leviathan', 'Leviathan', 3, {40, 100, 255}, {110, 230, 255}}, {'garuda', 'Garuda', 3, {60, 220, 90}, {200, 255, 150}}, {'shiva', 'Shiva', 1, {80, 160, 255}, {200, 240, 255}}, {'ramuh', 'Ramuh', 2, {160, 80, 255}, {255, 230, 120}},
    {'diabolos', 'Diabolos', 4, {140, 30, 230}, {255, 90, 120}}, {'bahamut', 'Bahamut', 0, {80, 100, 255}, {170, 210, 255}}, {'odin', 'Odin', 4, {180, 30, 40}, {255, 150, 70}}, {'alexander', 'Alexander', 2, {255, 210, 120}, {255, 250, 220}}, {'caitsith', 'Cait Sith', 4, {255, 100, 180}, {255, 230, 150}}, {'siren', 'Siren', 3, {80, 230, 180}, {230, 255, 180}},
    {'altana', 'Altana', 4, {120, 235, 215}, {230, 255, 245}}, {'corse', 'Corse', 4, {150, 60, 200}, {190, 255, 120}}, {'skeleton', 'Skeleton', 4, {150, 60, 200}, {190, 255, 120}}}
M.POSES = {{'stand', 'Stands', 'It only stands there'}, {'attack', 'Attack', 'One strike'}, {'attackb', 'Attack 2', 'Another strike of its own'}, {'attackc', 'Attack 3', 'A third one'}, {'cast', 'Casts', 'It gathers a spell, and lets it go'}, {'astral', 'Astral Flow', 'What it does in its Astral Flow: Judgment Bolt, Howling Moon, Zantetsuken ...'}, {'any', 'Surprise', 'Another one each time'}, {'kiss', 'Famous Move', 'Its best known one, from start to end: Diamond Dust, Zantetsuken, Megaflare'}, {'snap', 'Kiss And Snap', 'Shiva breathes the cold at it, turns away, and snaps her fingers'}}
M.ASIDES = {{'beyond', 'Beyond It', 0}, {'right', 'To Its Right', 90}, {'left', 'To Its Left', -90}, {'corner', 'Beyond, To The Right', 45}, {'front', 'In Front Of It', 180}}
local HAS = {}                                           -- avatar -> {motion -> how long}: avatars/moves.txt, only read as numbers
do
    local f = io.open(PICS .. 'avatars/moves.txt', 'r')
    if f then
        for l in f:lines() do local n, r = l:match('^(%l+)|([%d:.,]+)'); if n then HAS[n] = {}; for a, b in r:gmatch('(%d+):([%d.]+)') do HAS[n][tonumber(a)] = tonumber(b) end end end
        f:close()
    end
end
local LEANS = {phoenix = {60, 0.92}, altana = {38, 0.95}, corse = {20, 0.72}, skeleton = {32, 0.62}, carbuncle = {10, 0.5}, caitsith = {14, 0.5}, fenrir = {16, 0.75}, titan = {24, 0.95}, alexander = {8, 1}, odin = {14, 0.9}, bahamut = {30, 1}, leviathan = {26, 0.95}}      -- (the others: 28, 0.8)
local MOTION = {stand = 0, attack = 1, attackb = 2, attackc = 3, cast = 4, astral = 6, kiss = 9, snap = 9}
local function can(name, pose) local h = HAS[name] or {}; if pose == 'any' then return h[1] and h[6] end if pose == 'snap' and name ~= 'shiva' then return end return h[MOTION[pose]] end      -- (Shiva has two of those: out of the ice and with the game's own Diamond Dust round it, or only the kiss and the snap)
local OF_ELEMENT = {[0] = 'ifrit', 'shiva', 'garuda', 'titan', 'ramuh', 'leviathan', 'carbuncle', 'fenrir'}
local function names(l) local n = {}; for i, q in ipairs(l) do n[q[1]] = i end return n end
local AVATAR = names(M.AVATARS)
local SHAPE, SURF, COL, MOVE, END, WHO, WHEN = names(M.SHAPES), names(M.SURFACES), names(M.COLORS), names(M.MOVES), names(M.ENDS), names(M.WHO), names(M.WHEN)
local FORM, ACT, BODY = names(M.FORMS), names(M.ACTS), names(M.BODIES)
local POSE = names(M.POSES)
local BODY_OF = {[0] = 'fire', 'ice', 'glow', 'stone', 'bolt', 'water', 'glow', 'shadow'}      -- (by element)
local KIND = {}
for _, k in ipairs(M.KINDS) do for _, n in ipairs(k[4]) do KIND[n] = k end end
local ELEMENT = {[0] = {255, 95, 45}, {120, 225, 255}, {95, 255, 130}, {235, 190, 70}, {215, 120, 255}, {70, 135, 255}, {255, 250, 215}, {140, 80, 235}}

---- the ones it comes with: {key, name, group, statuses, icon, on, {shape, surface, colour, motion, ending, who, when}, more}
local SHADOWS = {[66] = 1, [36] = 1, [444] = 2, [445] = 3, [446] = 4}
M.RULES = {
    {'stoneskin', 'Stoneskin', 'buff', {37}, 37, true, {'shell', 'stone', 'amber', 'still', 'shatter', 'party', 'faint'}, {crack = true, tip = 'It cracks with every hit it takes, and shatters when it\'s gone'}},
    {'shadows', 'Shadows', 'buff', {66, 36, 444, 445, 446}, 66, true, {'images', 'hex', 'blue', 'up', 'melt', 'party', 'faint'}, {number = true, tip = 'Utsusemi, Blink and Occultation. As Shadow Images or floating shields there\'s one for each shadow left'}},
    {'haste', 'Haste', 'buff', {33, 580}, 33, true, {'clocks', 'glass', 'gold', 'still', 'spin', 'party', 'stay'}, {plates = 4, tip = 'Clocks float round whoever is hasted, their hands racing, as in the old Final Fantasies'}},
    {'phalanx', 'Phalanx', 'buff', {116}, 116, false, {'shell', 'scales', 'white', 'up', 'fade', 'me', 'hit'}},
    {'protect', 'Protect', 'buff', {40}, 40, false, {'dome', 'hex', 'blue', 'up', 'fade', 'me', 'faint'}},
    {'shell', 'Shell', 'buff', {41}, 41, false, {'dome', 'glass', 'green', 'round', 'fade', 'me', 'faint'}},
    {'aquaveil', 'Aquaveil', 'buff', {39}, 39, false, {'bubble', 'water', 'cyan', 'round', 'burst', 'me', 'faint'}},
    {'barspell', 'Bar-Element', 'buff', {100, 101, 102, 103, 104, 105}, 100, false, {'column', 'runes', 'elem', 'round', 'sink', 'me', 'faint'}, {tip = 'Barfire, Barblizzard ... each in its own color'}},
    {'barstatus', 'Bar-Status', 'buff', {106, 107, 108, 109, 110, 111, 112, 286}, 106, false, {'column', 'rose', 'purple', 'round', 'sink', 'me', 'faint'}},
    {'spikes', 'Spikes', 'buff', {34, 35, 38, 173}, 34, true, {'cage', 'lightning', 'elem', 'flicker', 'fade', 'me', 'hit'}, {avatar = 'elem', tip = 'Blaze, Ice, Shock and Dread Spikes: Ifrit, Shiva, Ramuh or Fenrir rises with them'}},
    {'scherzo', 'Scherzo', 'buff', {222}, 222, false, {'dome', 'rose', 'gold', 'round', 'shatter', 'party', 'faint'}},
    {'migawari', 'Migawari', 'buff', {471}, 471, true, {'crystal', 'feather', 'white', 'still', 'shatter', 'party', 'faint'}},
    {'mazurka', 'Mazurka', 'buff', {219, 176}, 219, true, {'chick', 'feather', 'gold', 'up', 'spin', 'party', 'stay'}, {plates = 6, tip = 'Chocobo Mazurka, Raptor Mazurka and Chocobo Jig: baby chocobos run round you'}},
    {'magicshield', 'Magic Shield', 'buff', {152}, 152, true, {'bubble', 'stars', 'purple', 'round', 'burst', 'party', 'faint'}},
    {'mightyguard', 'Mighty Guard', 'buff', {604}, 604, true, {'plates', 'water', 'blue', 'up', 'shatter', 'party', 'faint'}, {number = true}},
    {'reraise', 'Reraise', 'buff', {113}, 113, true, {'halo', 'runes', 'gold', 'round', 'rise', 'party', 'stay'}, {sink = true, tip = 'A halo over your head. Its light goes round it as the time runs out'}},
    {'sleep', 'Sleep', 'en', {2, 19, 193}, 2, true, {'zzz', 'hex', 'purple', 'still', 'fade', 'both', 'stay'}, {number = true}},
    {'bind', 'Bind', 'en', {11}, 11, true, {'circle', 'stars', 'purple', 'round', 'shatter', 'both', 'stay'}, {number = true}},
    {'gravity', 'Gravity', 'en', {12, 567}, 12, true, {'pull', 'nebula', 'purple', 'still', 'fade', 'both', 'stay'}, {number = false}},
    {'petrify', 'Petrify', 'en', {7, 18}, 7, true, {'shell', 'stone', 'white', 'still', 'shatter', 'both', 'stay'}, {number = true}},
    {'stun', 'Stun', 'en', {10}, 10, true, {'stuns', 'stars', 'gold', 'round', 'blink', 'both', 'stay'}, {number = false, plates = 3}},
    {'silence', 'Silence', 'en', {6, 29}, 6, true, {'dome', 'crack', 'cyan', 'still', 'shatter', 'both', 'faint'}, {number = false}},
    {'paralyze', 'Paralyze', 'en', {4, 566}, 4, true, {'jolt', 'lightning', 'blue', 'flicker', 'blink', 'both', 'stay'}, {number = false, plates = 4}},
    {'slow', 'Slow', 'en', {13, 565}, 13, true, {'clocks', 'glass', 'purple', 'still', 'fall', 'both', 'stay'}, {plates = 3, turn = 0, sink = true, tip = 'The same clocks, but they crawl, and backwards'}},
    {'blind', 'Blind', 'en', {5}, 5, true, {'murk', 'nebula', 'purple', 'still', 'fade', 'both', 'stay'}, {number = false}},
    {'poison', 'Poison', 'en', {3, 540}, 3, true, {'bubbles', 'hex', 'green', 'up', 'melt', 'both', 'stay'}, {number = false}},
    {'addle', 'Addle', 'en', {21}, 21, true, {'tornado', 'nebula', 'pink', 'round', 'melt', 'both', 'faint'}, {number = false}},
    {'terror', 'Terror', 'en', {28}, 28, true, {'spire', 'flame', 'purple', 'up', 'fall', 'both', 'stay'}, {number = false}},
    {'charm', 'Charm', 'en', {14, 17}, 14, true, {'hearts', 'hex', 'pink', 'up', 'rise', 'both', 'stay'}, {number = false}},
    {'doom', 'Doom', 'en', {15}, 15, true, {'skulls', 'hex', 'purple', 'still', 'burn', 'both', 'stay'}, {number = true}},
    {'curse', 'Curse', 'en', {9, 20, 30}, 9, true, {'skulls', 'hex', 'red', 'still', 'melt', 'both', 'stay'}, {number = false}},
    {'amnesia', 'Amnesia', 'en', {16}, 16, true, {'planet', 'nebula', 'purple', 'round', 'fade', 'both', 'faint'}, {number = false}},
    {'dia', 'Dia', 'en', {134}, 134, false, {'column', 'stars', 'white', 'up', 'fade', 'both', 'faint'}, {number = false}},
    {'bio', 'Bio', 'en', {135}, 135, false, {'fountain', 'flame', 'purple', 'up', 'melt', 'both', 'faint'}, {number = false}},
    {'disease', 'Disease', 'en', {8, 31}, 8, false, {'bubbles', 'hex', 'amber', 'up', 'melt', 'both', 'stay'}, {number = false}},
    {'flash', 'Flash', 'en', {156}, 156, false, {'star', 'glass', 'white', 'flicker', 'burst', 'both', 'faint'}, {number = false}},
    {'elegy', 'Elegy', 'en', {194}, 194, false, {'notes', 'hex', 'purple', 'up', 'fall', 'both', 'stay'}, {number = false}},
    {'requiem', 'Requiem', 'en', {192}, 192, false, {'notes', 'hex', 'red', 'up', 'fall', 'both', 'stay'}, {number = false}},
    {'threnody', 'Threnody', 'en', {217}, 217, false, {'notes', 'hex', 'cyan', 'up', 'fall', 'both', 'stay'}, {number = false}},
    {'nocturne', 'Nocturne', 'en', {223}, 223, false, {'notes', 'hex', 'blue', 'up', 'fall', 'both', 'stay'}, {number = false}},
    {'burn', 'Burn', 'en', {128}, 128, false, {'shell', 'flame', 'ember', 'up', 'burn', 'both', 'faint'}, {number = false}},
    {'frost', 'Frost', 'en', {129}, 129, false, {'snow', 'frost', 'cyan', 'still', 'fade', 'both', 'stay'}, {number = false}},
    {'choke', 'Choke', 'en', {130}, 130, false, {'tornado', 'feather', 'green', 'round', 'fade', 'both', 'faint'}, {number = false}},
    {'rasp', 'Rasp', 'en', {131}, 131, false, {'column', 'stone', 'amber', 'still', 'sink', 'both', 'faint'}, {number = false}},
    {'shock', 'Shock', 'en', {132}, 132, false, {'cage', 'lightning', 'purple', 'flicker', 'blink', 'both', 'faint'}, {number = false}},
    {'drown', 'Drown', 'en', {133}, 133, false, {'fountain', 'water', 'blue', 'up', 'sink', 'both', 'faint'}, {number = false}},
    {'helix', 'Helix', 'en', {186}, 186, false, {'helix', 'runes', 'purple', 'up', 'spin', 'both', 'faint'}, {number = false}},
    {'kaustra', 'Kaustra', 'en', {23}, 23, false, {'pyramid', 'flame', 'purple', 'up', 'burn', 'both', 'faint'}, {number = false}},
    {'defdown', 'Defense Down', 'en', {149, 558}, 149, false, {'shell', 'crack', 'red', 'still', 'shatter', 'both', 'faint'}, {number = false}},
    {'atkdown', 'Attack Down', 'en', {147, 557}, 147, false, {'swords', 'crack', 'red', 'still', 'fall', 'both', 'faint'}, {number = false}},
    {'evadown', 'Evasion Down', 'en', {148, 562}, 148, false, {'rings', 'crack', 'orange', 'round', 'fall', 'both', 'faint'}, {number = false}},
    {'accdown', 'Accuracy Down', 'en', {146, 561}, 146, false, {'rings', 'nebula', 'orange', 'round', 'fall', 'both', 'faint'}, {number = false}},
    {'mdefdown', 'Mag. Def. Down', 'en', {167, 560}, 167, false, {'gem', 'crack', 'pink', 'round', 'shatter', 'both', 'faint'}, {number = false}},
    {'mevadown', 'Mag. Eva. Down', 'en', {404, 564}, 404, false, {'lotus', 'crack', 'pink', 'round', 'fall', 'both', 'faint'}, {number = false}},
    {'dazes', 'Dazes', 'en', {386, 387, 388, 389, 390, 391, 392, 393, 394, 395, 396, 397, 398, 399, 400, 448, 449, 450, 451, 452}, 386, false, {'rings', 'rose', 'pink', 'round', 'spin', 'both', 'faint'}, {number = false}},
    {'gambit', 'Gambit, Rayke', 'en', {536, 571}, 536, false, {'runes', 'hex', 'red', 'round', 'burst', 'both', 'stay'}, {number = false}},
    {'inundation', 'Inundation', 'en', {597}, 597, false, {'fountain', 'water', 'cyan', 'up', 'sink', 'both', 'faint'}, {number = false}},
    {'asylum', 'Asylum', 'ja', {492}, 492, true, {'dome', 'glass', 'gold', 'round', 'shatter', 'party', 'stay'}, {number = true, crack = true, sink = true, tip = 'It counts down, cracks as it runs out, and shatters'}},
    {'fealty', 'Fealty', 'ja', {344}, 344, true, {'column', 'rose', 'white', 'up', 'burst', 'party', 'faint'}, {number = true, sink = true}},
    {'sentinel', 'Sentinel', 'ja', {62}, 62, true, {'plates', 'glass', 'gold', 'up', 'shatter', 'party', 'stay'}, {number = true, crack = true, plates = 4}},
    {'rampart', 'Rampart', 'ja', {623}, 623, true, {'dome', 'stone', 'white', 'still', 'shatter', 'party', 'faint'}, {number = true, crack = true}},
    {'palisade', 'Palisade', 'ja', {478}, 478, true, {'plates', 'hex', 'cyan', 'up', 'shatter', 'party', 'faint'}, {number = true}},
    {'invincible', 'Invincible', 'ja', {50}, 50, true, {'crystal', 'glass', 'gold', 'beat', 'shatter', 'party', 'stay'}, {number = true, crack = true, sink = true}},
    {'perfectdodge', 'Perfect Dodge', 'ja', {49}, 49, true, {'cage', 'stars', 'green', 'round', 'burst', 'party', 'stay'}, {number = true}},
    {'defender', 'Defender', 'ja', {57}, 57, true, {'turtle', 'scutes', 'green', 'still', 'shatter', 'party', 'faint'}, {number = false, tip = 'A turtle\'s shell on your back'}},
    {'reprisal', 'Reprisal', 'ja', {403}, 403, false, {'plates', 'feather', 'white', 'up', 'burst', 'me', 'hit'}, {number = true}},
    {'vallation', 'Vallation', 'ja', {531, 535}, 531, true, {'cage', 'runes', 'sunset', 'round', 'burn', 'party', 'faint'}, {number = true, tip = 'Valiance too'}},
    {'pflug', 'Pflug', 'ja', {533}, 533, false, {'column', 'runes', 'aurora', 'up', 'sink', 'me', 'faint'}, {number = true}},
    {'embolden', 'Embolden', 'ja', {534}, 534, true, {'crystal', 'runes', 'amber', 'up', 'burn', 'me', 'faint'}, {number = true}},
    {'liement', 'Liement', 'ja', {537}, 537, true, {'bubble', 'runes', 'rainbow', 'round', 'fall', 'party', 'stay'}, {number = true}},
    {'oneforall', 'One For All', 'ja', {538}, 538, true, {'dome', 'rose', 'aurora', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'battuta', 'Battuta', 'ja', {570}, 570, false, {'plates', 'runes', 'purple', 'up', 'burst', 'me', 'hit'}, {number = true}},
    {'sforzo', 'Sforzo', 'ja', {522}, 522, true, {'crystal', 'flame', 'rainbow', 'up', 'fall', 'party', 'stay'}, {number = true}},
    {'manawall', 'Mana Wall', 'ja', {437}, 437, true, {'shell', 'lightning', 'purple', 'flicker', 'fall', 'party', 'hit'}, {number = true}},
    {'thirdeye', 'Third Eye', 'ja', {67}, 67, false, {'cage', 'glass', 'white', 'round', 'burst', 'me', 'faint'}},
    {'yaegasumi', 'Yaegasumi', 'ja', {501}, 501, true, {'cage', 'feather', 'pink', 'round', 'burst', 'me', 'stay'}, {number = true}},
    {'counterstance', 'Counterstance', 'ja', {61}, 61, false, {'shell', 'flame', 'orange', 'up', 'burn', 'me', 'faint'}},
    {'fandance', 'Fan Dance', 'ja', {411}, 411, false, {'cage', 'feather', 'cyan', 'round', 'fade', 'me', 'hit'}},
    {'foil', 'Foil', 'ja', {568}, 568, false, {'plates', 'lightning', 'cyan', 'flicker', 'burst', 'me', 'faint'}, {number = true}},
    {'mightystrikes', 'Mighty Strikes', 'sp', {44}, 44, true, {'swords', 'flame', 'red', 'flicker', 'burst', 'party', 'faint'}, {number = true}},
    {'hundredfists', 'Hundred Fists', 'sp', {46}, 46, true, {'rings', 'lightning', 'ember', 'flicker', 'burst', 'party', 'faint'}, {number = true}},
    {'manafont', 'Manafont', 'sp', {47}, 47, true, {'discs', 'runes', 'purple', 'round', 'fall', 'party', 'faint'}, {number = true}},
    {'chainspell', 'Chainspell', 'sp', {48}, 48, true, {'helix', 'chain', 'pink', 'up', 'spin', 'party', 'faint'}, {number = true, plates = 3}},
    {'bloodweapon', 'Blood Weapon', 'sp', {51}, 51, true, {'bat', 'water', 'red', 'round', 'melt', 'party', 'stay'}, {number = true, plates = 6}},
    {'soulvoice', 'Soul Voice', 'sp', {52}, 52, true, {'petals', 'rose', 'gold', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'meikyo', 'Meikyo Shisui', 'sp', {54}, 54, true, {'swords', 'petals', 'pink', 'up', 'shatter', 'party', 'faint'}, {number = true}},
    {'astralflow', 'Astral Flow', 'sp', {55}, 55, true, {'pyramid', 'nebula', 'aurora', 'round', 'rise', 'party', 'faint'}, {number = true, avatar = 'bahamut', pose = 'astral'}},
    {'spiritsurge', 'Spirit Surge', 'sp', {126}, 126, true, {'dragon', 'scales', 'blue', 'still', 'rise', 'party', 'faint'}, {number = true}},
    {'azurelore', 'Azure Lore', 'sp', {163}, 163, true, {'discs', 'water', 'ocean', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'overdrive', 'Overdrive', 'sp', {166}, 166, true, {'cube', 'gears', 'orange', 'round', 'blink', 'party', 'faint'}, {number = true}},
    {'trance', 'Trance', 'sp', {376}, 376, true, {'petals', 'feather', 'pink', 'round', 'spin', 'party', 'faint'}, {number = true}},
    {'tabularasa', 'Tabula Rasa', 'sp', {377}, 377, true, {'pyramid', 'runes', 'gold', 'round', 'burn', 'party', 'faint'}, {number = true}},
    {'soulenslave', 'Soul Enslavement', 'sp', {497}, 497, true, {'cage', 'chain', 'purple', 'round', 'melt', 'party', 'faint'}, {number = true}},
    {'bolster', 'Bolster', 'sp', {513}, 513, true, {'rings', 'runes', 'green', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'brazenrush', 'Brazen Rush', 'sp', {490}, 490, true, {'swords', 'lightning', 'ember', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'innerstrength', 'Inner Strength', 'sp', {491}, 491, true, {'tower', 'flame', 'gold', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'subtlesorcery', 'Subtle Sorcery', 'sp', {493}, 493, true, {'spire', 'nebula', 'purple', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'stymie', 'Stymie', 'sp', {494}, 494, true, {'gem', 'rose', 'pink', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'intervene', 'Intervene', 'sp', {496}, 496, true, {'plates', 'rose', 'white', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'unleash', 'Unleash', 'sp', {498}, 498, true, {'leaves', 'vines', 'green', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'clarioncall', 'Clarion Call', 'sp', {499}, 499, true, {'notes', 'rose', 'aurora', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'overkill', 'Overkill', 'sp', {500}, 500, true, {'shooting', 'stars', 'orange', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'mikage', 'Mikage', 'sp', {502}, 502, true, {'discs', 'runes', 'blue', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'flyhigh', 'Fly High', 'sp', {503}, 503, true, {'dragon', 'feather', 'cyan', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'astralconduit', 'Astral Conduit', 'sp', {504}, 504, true, {'pyramid', 'stars', 'cyan', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'unbridledwisdom', 'Unbridled Wisdom', 'sp', {505}, 505, true, {'fountain', 'water', 'ocean', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'grandpas', 'Grand Pas', 'sp', {507}, 507, true, {'lotus', 'petals', 'pink', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'widenedcompass', 'Widened Compass', 'sp', {508}, 508, true, {'planet', 'runes', 'green', 'round', 'burst', 'party', 'faint'}, {number = true}},
    {'subterfuge', 'Odyllic Subterfuge', 'sp', {509}, 509, true, {'runes', 'hex', 'purple', 'round', 'burst', 'all', 'faint'}, {number = true}},
    {'benediction', 'Benediction', 'sp', nil, nil, true, {'column', 'rose', 'white', 'up', 'burst', 'party', 'once'}, {ja = 18, secs = 4}},
    {'familiar', 'Familiar', 'sp', nil, nil, true, {'leaves', 'vines', 'amber', 'up', 'burst', 'party', 'once'}, {ja = 24, secs = 4}},
    {'eagleeye', 'Eagle Eye Shot', 'sp', nil, nil, true, {'shooting', 'stars', 'gold', 'up', 'burst', 'party', 'once'}, {ja = 26, secs = 4}},
    {'mijin', 'Mijin Gakure', 'sp', nil, nil, true, {'shell', 'flame', 'ember', 'up', 'burst', 'party', 'once'}, {ja = 28, secs = 4}},
    {'wildcard', 'Wild Card', 'sp', nil, nil, true, {'cards', 'hex', 'gold', 'up', 'burst', 'party', 'once'}, {ja = 96, secs = 4}},
    {'larceny', 'Larceny', 'sp', nil, nil, true, {'tornado', 'feather', 'green', 'up', 'burst', 'party', 'once'}, {ja = 328, secs = 4}},
    {'cuttingcards', 'Cutting Cards', 'sp', nil, nil, true, {'dice', 'hex', 'red', 'up', 'burst', 'party', 'once'}, {ja = 339, secs = 4}},
    {'heady', 'Heady Artifice', 'sp', nil, nil, true, {'cube', 'circuit', 'cyan', 'up', 'burst', 'party', 'once'}, {ja = 340, secs = 4}},
    {'caper', 'Caper Emissarius', 'sp', nil, nil, true, {'runes', 'hex', 'gold', 'up', 'burst', 'party', 'once'}, {ja = 342, secs = 4}},
    {'k_me', 'You', 'ko', nil, nil, true, {'skull', 'glass', 'cyan', 'still', 'rise', 'me', 'stay'}, {plates = 1, tip = 'When you\'re down, until you\'re up again'}},
    {'k_party', 'Your Party', 'ko', nil, nil, true, {'skull', 'glass', 'cyan', 'still', 'rise', 'party', 'stay'}, {plates = 1, tip = 'Anyone in your party who\'s down'}},
    {'k_near', 'Others Near', 'ko', nil, nil, true, {'skull', 'glass', 'purple', 'still', 'rise', 'party', 'stay'}, {plates = 1, tip = 'Any other player near you who\'s down: the closest six'}},
    {'x_mob', 'Monsters', 'die', nil, nil, true, {'orbs', 'glass', 'cyan', 'up', 'rise', 'foes', 'once'}, {secs = 2.4, gone = true, way = 'blow', bare = true, tip = 'Any monster you or your party were fighting, as it dies'}},
    {'x_nm', 'Notorious', 'die', nil, nil, true, {'orbs', 'glass', 'cyan', 'up', 'rise', 'foes', 'once'}, {secs = 2.4, gone = true, way = 'blow', bare = true, tip = 'The notorious ones have a look of their own'}},
    {'h_magic', 'By A Spell', 'hit', nil, 41, true, {'bubble', 'hex', 'elem', 'up', 'fade', 'party', 'once'}, {secs = 2, size = 115, tip = 'A big barrier in the spell\'s color, and a wave across it from where it came'}},
    {'h_move', 'By A Move', 'hit', nil, 150, true, {'wall', 'glass', 'red', 'up', 'shatter', 'party', 'once'}, {secs = 1.6, tip = 'A monster\'s special move or weapon skill'}},
    {'h_melee', 'By An Attack', 'hit', nil, 40, false, {'wall', 'hex', 'blue', 'still', 'fade', 'me', 'once'}, {secs = 0.8, tip = 'Every ordinary hit that lands'}},
    {'h_resist', 'You Resist', 'hit', nil, 152, true, {'dome', 'rose', 'white', 'round', 'burst', 'party', 'once'}, {secs = 1.4, tip = 'A spell or its effect is resisted'}},
    {'h_raise', 'Raised', 'hit', nil, 113, true, {'phoenix', 'feather', 'ember', 'still', 'rise', 'party', 'once'}, {secs = 4, tip = 'Somebody gets back up: Raise, Arise or Reraise'}},
    {'h_ally', 'Friendly Spell', 'hit', nil, 42, false, {'column', 'stars', 'elem', 'up', 'sink', 'party', 'once'}, {secs = 2, tip = 'Any spell from a friend: cures, Haste ... The ones with a shield of their own keep it'}},
    {'h_ws', 'Weapon Skill', 'hit', nil, 56, false, {'shooting', 'stars', 'gold', 'up', 'burst', 'me', 'once'}, {secs = 1.6, tip = 'You use one. For your party too, when Who Gets It says so'}},
    {'h_ja', 'Any Ability', 'hit', nil, 45, false, {'rings', 'runes', 'cyan', 'round', 'burst', 'me', 'once'}, {secs = 1.6, tip = 'You use any ability. The ones with a shield of their own keep it'}},
}
-- whole looks for somebody who's down: {key, name, what it is, what's different from a plain one}
M.FALLEN = {{'skull', 'Skull', 'In cold fire, looking about', {shape = 'skull', color = 'cyan', plates = 1}}, {'reaper', 'Red Skull', 'The same, and angrier', {shape = 'skull', color = 'ember', plates = 1, size = 125}}, {'phoenix', 'Phoenix', 'Hunched over them, wings spread', {shape = 'guard', guard = 'phoenix', color = 'gold'}},
    {'altana', 'Altana', 'The goddess bends down to them', {shape = 'guard', guard = 'altana', color = 'white'}}, {'corse', 'Corse', 'Come to collect', {shape = 'guard', guard = 'corse', color = 'purple'}}, {'skeleton', 'Skeleton', 'Stooping to see who it is', {shape = 'guard', guard = 'skeleton', color = 'purple'}},
    {'carbuncle', 'Carbuncle', 'Sits with them', {shape = 'guard', guard = 'carbuncle', color = 'cyan'}}, {'butterfly', 'Souls', 'Butterflies rise from them', {shape = 'butterfly', color = 'aurora', plates = 1}}, {'vulture', 'Vultures', 'Four, waiting. Now and then one can\'t', {shape = 'vulture', color = 'red', plates = 4, turn = 0}},
    {'hound', 'Hounds', 'Three undead hounds', {shape = 'hound', color = 'red', plates = 3, turn = 0}}, {'moogle', 'Moogles', 'They came to say goodbye, kupo', {shape = 'moogle', color = 'white', plates = 6, turn = 0}}, {'chick', 'Chicks', 'Wondering why nobody gets up', {shape = 'chick', color = 'gold', plates = 6, turn = 0}},
    {'tonberry', 'Tonberries', 'A ring of lanterns', {shape = 'tonberry', color = 'green', plates = 6, turn = 0}}, {'ghost', 'Ghosts', 'They drift round and round', {shape = 'ghost', color = 'purple', plates = 4, turn = 60}}, {'bat', 'Bats', 'A cloud of them', {shape = 'bat', color = 'red', plates = 8}},
    {'beam', 'Raise Me', 'A tall gold beam, seen from far off', {shape = 'column', surface = 'rose', color = 'gold', move = 'up', tall = 200, size = 80}}, {'halo', 'Halo', 'Light over them', {shape = 'halo', surface = 'runes', color = 'white', move = 'round'}}, {'orbs', 'Will-O\'-Wisps', 'Small lights keep them company', {shape = 'orbs', color = 'aurora', plates = 6, turn = 50}},
    {'crystal', 'Crystal', 'Kept safe in it', {shape = 'gem', surface = 'diamond', color = 'cyan', move = 'up', size = 130}}, {'stone', 'Statue', 'Their body turns to stone', {shape = 'shell', surface = 'stone', color = 'white', body = 'stone', bare = true}}, {'ghostly', 'Faded', 'Their body goes pale and see-through', {shape = 'shell', surface = 'glass', color = 'white', body = 'ghostly', bare = true}},
    {'pyre', 'Pyreflies', 'Lights drift from them, and curl away upward', {shape = 'pyre', color = 'aurora', plates = 3}}, {'caitsith', 'Cait Sith', 'Bends down to look', {shape = 'guard', guard = 'caitsith', color = 'pink'}}, {'fenrir', 'Fenrir', 'Keeps watch over them', {shape = 'guard', guard = 'fenrir', color = 'purple'}}, {'odin', 'Odin', 'Come for a warrior', {shape = 'guard', guard = 'odin', color = 'red'}}, {'pixie', 'Pixies', 'They flutter round, wanting to help', {shape = 'pixie', color = 'pink', plates = 4, turn = 60}},
    {'sheep', 'Sheep', 'Gathered round, chewing', {shape = 'sheep', color = 'white', plates = 6, turn = 0}}, {'mandragora', 'Mandragoras', 'They dance on, whatever happens', {shape = 'mandragora', color = 'green', plates = 6}, 'Mandra'}, {'zzz', 'Only Sleeping', 'Or so they say', {shape = 'zzz', color = 'cyan'}, 'Asleep'}, {'swords', 'Swords', 'A ring of blades keeps them safe', {shape = 'swords', surface = 'glass', color = 'cyan', turn = 40}},
    {'lotus', 'Flower Bed', 'They lie in a great flower', {shape = 'lotus', surface = 'petals', color = 'pink', turn = 30}, 'Flowers'}, {'egg', 'Phoenix Egg', 'Fire in a shell, waiting', {shape = 'egg', surface = 'flame', color = 'ember', move = 'up', size = 120}, 'Egg'}, {'glass', 'Hourglass', 'The sand is running', {shape = 'hourglass', surface = 'stars', color = 'gold', move = 'up', size = 110}, 'Sand'}, {'snow', 'Snowed In', 'It\'s been a while', {shape = 'snow', color = 'white', body = 'snow'}, 'Snow'},
    {'night', 'Stardust', 'Their body is the night sky', {shape = 'orbs', color = 'aurora', body = 'night', plates = 6, turn = 40}}, {'notes', 'Requiem', 'A slow song rises from them', {shape = 'notes', color = 'purple', turn = 50}}}
-- how a monster can go: {key, name, what it is, its look, its picture}. gone: the body itself dissolves; gwait: how long until it starts to
M.DEATHS = {{'blow', 'Last Blow', 'By what killed it: fire burns it, ice freezes it, thunder strikes it down ... Skillchains count', {way = 'blow'}, 'x_blow', 'By Blow'}, {'mix', 'Surprise', 'Another one of these each time', {way = 'mix'}, 'dice'}, {'light', 'Drifting Lights', 'It comes apart into light', {color = 'cyan', bare = true, secs = 1.6}, 'orbs', 'Lights'},
    {'burn', 'Burns Away', 'Fire eats it from within', {shape = 'column', surface = 'flame', color = 'ember', move = 'up', ends = 'burn', power = 60, body = 'magma', gwait = 0.3, secs = 1.9}, 'b_fire', 'Burns'}, {'freeze', 'Shatters', 'Frozen solid, and then in pieces', {shape = 'crystal', surface = 'frost', color = 'cyan', move = 'still', ends = 'shatter', body = 'ice', gwait = 1.3, secs = 1.7}, 'b_ice'},
    {'stone', 'Crumbles', 'It turns to stone, and the stone to dust', {color = 'amber', bare = true, body = 'stone', gwait = 0.8, secs = 2.2}, 'b_stone', 'Dust'}, {'fade', 'Old School', 'A crimson glow, and it\'s gone, like in the old games', {color = 'red', bare = true, body = 'glow', bcol = 'red', gwait = 0.3, secs = 1.8}, 'b_blood', 'Crimson'},
    {'portal', 'Dark Portal', 'Black circles open, and it sinks into shadow', {shape = 'discs', surface = 'nebula', color = 'purple', move = 'round', ends = 'fall', body = 'shadow', gwait = 0.4, secs = 2.0}, 'discs', 'Portal'}, {'reaper', 'The Reaper', 'Corse comes to collect', {color = 'purple', bare = true, body = 'shadow', avatar = 'corse', pose = 'attack', adist = 140, gwait = 1.2, secs = 3}, 'a_corse', 'Reaper'},
    {'odin', 'Zantetsuken', 'Odin rides up, and one cut goes right through it. The top half slides off', {color = 'red', bare = true, avatar = 'odin', pose = 'kiss', go = 'cut', gwait = 2.2, secs = 5.1}, 'a_odin', 'Zantets'}, {'souls', 'Souls', 'Butterflies leave it, and it goes in white light', {shape = 'butterfly', color = 'aurora', body = 'holy', gwait = 0.3, glast = 1.4, secs = 2.6}, 'butterfly'}, {'skull', 'Skull', 'A burning skull is all that\'s left', {shape = 'skull', color = 'ember', plates = 1, size = 170, glast = 1.2, secs = 3.2}, 'skullred'},
    {'code', 'Deleted', 'Green code, and no more of it', {color = 'green', bare = true, body = 'code', gwait = 0.5, secs = 2.2}, 'b_code'}, {'gold', 'Turned To Gold', 'A statue of gold, then gold dust', {color = 'gold', bare = true, body = 'gold', gwait = 1.1, secs = 2.8}, 'b_gold', 'Gold'}, {'stars', 'Fireworks', 'Shooting stars in every color', {shape = 'shooting', color = 'rainbow', ends = 'burst', body = 'glitter', gwait = 0.3, secs = 2.6}, 'shooting', 'Firework'},
    {'moogle', 'Moogle Party', 'They\'re glad it\'s over, kupo', {shape = 'moogle', color = 'pink', plates = 6, glast = 1.6, secs = 3}, 'moogle', 'Moogles'}, {'torn2', 'Tornado II', 'The game\'s own Tornado II takes it', {shape = 'torn2', color = 'green', plates = 1, size = 120, ends = 'fade', go = 'spin', gwait = 0.7, glast = 1.9, secs = 4.2}, 'torn2', 'Tornado II'}, {'blown', 'Blown Away', 'A whirlwind takes it', {shape = 'tornado', surface = 'feather', color = 'green', move = 'round', ends = 'rise', gwait = 0.2, secs = 1.8}, 'tornado', 'Blown'}, {'wash', 'Washed Away', 'Waves close over it', {shape = 'fountain', surface = 'water', color = 'ocean', move = 'up', ends = 'sink', body = 'water', gwait = 0.3, secs = 1.9}, 'fountain', 'Washed'},
    {'struck', 'Struck Down', 'Lightning, and only sparks are left', {shape = 'column', surface = 'lightning', color = 'purple', move = 'flicker', ends = 'blink', body = 'bolt', gwait = 0.3, secs = 1.6}, 'b_bolt', 'Struck'}, {'petal', 'Flowers', 'Petals open where it stood', {shape = 'petals', surface = 'petals', color = 'pink', move = 'round', ends = 'spin', gwait = 0.3, secs = 2.6}, 'petals'},
    {'ghosts', 'Ghosts', 'They come for it, and it fades', {shape = 'ghost', color = 'purple', plates = 4, turn = 60, body = 'ghostly', gwait = 0.5, secs = 3}, 'ghost'},
    {'boss', 'Boss Fade', 'It shakes, flashes red, and slowly fades. As bosses always went', {color = 'red', bare = true, body = 'red', go = 'shake', secs = 3.0}, 'b_red', 'Boss'}, {'crumble', 'Boss Crumble', 'It shakes, flashes red, and goes from the top down', {color = 'red', bare = true, body = 'red', go = 'lines', secs = 2.8}, 'b_red', 'Crumble'}, {'pyre', 'Pyreflies', 'Its body turns to light, and the lights drift away', {shape = 'pyre', color = 'aurora', plates = 6, ends = 'fade', body = 'glow', bcol = 'cyan', gwait = 0.5, glast = 1.8, secs = 3.8}, 'pyre'},
    {'petri', 'Petrified', 'It turns to stone, stands there a moment, and bursts into pieces', {shape = 'shell', surface = 'stone', color = 'white', move = 'still', ends = 'shatter', body = 'stone', late = true, gwait = 1.45, glast = 0.35, secs = 1.6}, 'b_stone', 'Petrified'},
    {'cut', 'Cut In Two', 'A line of light, a moment of nothing, and the top half slides off', {color = 'white', bare = true, go = 'cut', secs = 3.0}, 'swords', 'Cut'}, {'toss', 'Mog Bomb', 'A Moogle Henchman throws his Mog Bomb at it. Kupo!', {shape = 'toss', color = 'ember', ends = 'rise', gwait = 3.35, glast = 1.0, secs = 5.3}, 'toss', 'Bomb!'}, {'blast', 'Blasts Off', 'Up and away, until it\'s a twinkle in the sky', {color = 'gold', bare = true, go = 'blast', secs = 1.9}, 'shooting', 'Blast'},
    {'tv', 'Switched Off', 'Like an old television: a line, a dot, nothing', {color = 'white', bare = true, body = 'static', go = 'tv', gwait = 0.35, secs = 1.4}, 'b_static', 'Off'}, {'into', 'Absorbed', 'Drawn into whoever killed it', {color = 'cyan', bare = true, body = 'glow', bcol = 'cyan', go = 'into', gwait = 0.25, secs = 1.6}, 'b_glow', 'Absorb'}, {'flat', 'Flattened', 'Titan comes down on it', {color = 'amber', bare = true, avatar = 'titan', pose = 'attack', adist = 130, go = 'flat', gwait = 1.9, secs = 3.9}, 'a_titan', 'Flat'},
    {'beam', 'Beamed Up', 'Thin as a ray, and gone upward', {shape = 'column', surface = 'glass', color = 'cyan', move = 'up', ends = 'rise', body = 'holo', go = 'beam', gwait = 0.5, secs = 2.0}, 'column', 'Beamed'}, {'hole', 'Swallowed', 'The ground opens and takes it', {shape = 'discs', surface = 'nebula', color = 'purple', move = 'round', ends = 'fall', body = 'shadow', go = 'shrink', gwait = 0.4, secs = 1.9}, 's_nebula', 'Swallow'}, {'spin', 'Spun Out', 'Round and round, like a coin', {shape = 'tornado', surface = 'glass', color = 'gold', move = 'round', ends = 'spin', body = 'gold', go = 'spin', gwait = 0.2, secs = 2.0}, 'planet', 'Spin'},
    {'pop', 'Popped', 'It swells, and pops like a bubble', {shape = 'bubble', surface = 'water', color = 'pink', move = 'round', ends = 'burst', go = 'pop', secs = 1.6}, 'bubble', 'Popped'}, {'avatar', 'Avatar', 'The avatar of the last blow\'s element finishes it', {color = 'elem', bare = true, avatar = 'elem', pose = 'attack', adist = 140, gwait = 1.6, secs = 3.2}, 'a_ifrit'}, {'mega', 'Megaflare', 'Bahamut, and a great deal of fire', {color = 'ember', bare = true, avatar = 'bahamut', pose = 'kiss', asize = 160, aside = 'corner', gwait = 3.2, secs = 5.4}, 'a_bahamut', 'Flare'},
    {'dust', 'Diamond Dust', 'Shiva comes out of a block of ice, blows it a kiss and throws her Diamond Dust. A great block of clear ice closes round it; she turns away, snaps her fingers, and it flies apart', {shape = 'berg', surface = 'diamond', color = 'cyan', move = 'still', ends = 'shatter', body = 'ice', avatar = 'shiva', pose = 'kiss', aside = 'corner', adist = 100, swait = 3.62, gwait = 4.97, glast = 0.35, secs = 5.06}, 'a_shiva', 'Shiva'}, {'dustsnap', 'Diamond Dust, Snap', 'Shiva gathers the cold over her head and throws it. It freezes; she turns away, snaps her fingers, and it breaks', {shape = 'crystal', surface = 'diamond', color = 'cyan', move = 'still', ends = 'shatter', body = 'ice', avatar = 'shiva', pose = 'snap', aside = 'right', adist = 160, swait = 3.92, gwait = 5.27, glast = 0.35, secs = 5.42}, 'm_shiva_snap', 'Snap'}, {'bombs', 'Self-Destruct', 'Eight bombs, grinning', {shape = 'bomb', color = 'ember', plates = 8, ends = 'burst', body = 'fire', gwait = 0.6, secs = 2.2}, 'bomb', 'Bombs'}, {'needle', 'Needles', 'Sabotenders run rings round it', {shape = 'cactuar', color = 'green', plates = 8, turn = 200, glast = 1.4, secs = 2.6}, 'cactuar'},
    {'grudge', 'Everyone\'s Grudge', 'They remember', {shape = 'tonberry', color = 'green', plates = 6, turn = 0, body = 'blood', gwait = 0.8, secs = 2.6}, 'tonberry', 'Grudge'}, {'winter', 'Winter', 'Snow covers it, and melts', {shape = 'snow', color = 'white', body = 'snow', gwait = 0.6, secs = 2.6}, 'snow'}, {'cards', 'Wild Card', 'Cards fly, and it spins away', {shape = 'cards', color = 'rainbow', body = 'glitter', go = 'spin', gwait = 0.3, secs = 2.2}, 'cards', 'Cards'}, {'heart', 'Charmed Away', 'It goes in hearts', {shape = 'hearts', color = 'pink', body = 'hearts', gwait = 0.3, secs = 2.3}, 'hearts', 'Hearts'},
    {'autumn', 'Autumn', 'Bark, and falling leaves', {shape = 'leaves', color = 'amber', body = 'wood', gwait = 0.6, secs = 2.6}, 'leaves'}, {'night', 'Stardust', 'It becomes the night sky, and scatters', {color = 'aurora', bare = true, body = 'night', gwait = 0.7, secs = 2.6}, 'b_night', 'Stardust'}, {'seal', 'Sealed Away', 'Runes and chains close on it, and draw in', {shape = 'egg', surface = 'chain', color = 'purple', move = 'round', ends = 'fall', body = 'runes', go = 'shrink', gwait = 0.9, secs = 2.0}, 's_chain', 'Sealed'}, {'bats', 'Bats', 'It breaks up into bats', {shape = 'bat', color = 'purple', plates = 8, ends = 'burst', body = 'shadow', gwait = 0.3, secs = 2.3}, 'bat'},
    {'rush', 'Chocobo Rush', 'Very small ones. They still flatten it', {shape = 'chick', color = 'gold', plates = 8, turn = 300, go = 'flat', gwait = 0.5, secs = 2.6}, 'chick', 'Chocobo'}, {'fairy', 'Fairy Dust', 'Pixies carry it off', {shape = 'pixie', color = 'pink', plates = 6, body = 'glitter', go = 'blast', gwait = 0.7, secs = 2.4}, 'pixie', 'Pixies'}, {'gem', 'Crystallized', 'All that\'s left is a crystal, and then not even that', {shape = 'gem', surface = 'diamond', color = 'cyan', move = 'up', ends = 'shatter', body = 'crystal', go = 'shrink', gwait = 0.5, secs = 1.8}, 'gem', 'Crystal'}, {'swarm', 'Swarm', 'Bees. Many bees', {shape = 'bee', color = 'gold', plates = 8, turn = 180, gwait = 0.3, secs = 2.4}, 'bee'}, {'sheep', 'Stampede', 'It should have counted them', {shape = 'sheep', color = 'white', plates = 8, turn = 250, go = 'flat', gwait = 0.5, secs = 2.6}, 'sheep', 'Sheep'}}
-- how the body itself goes: {key, name, its number for the helper}
M.GOES = {{'melt', 'Dissolves', 'It comes apart, its edges alight'}, {'shrink', 'Shrinks Away', 'Into the ground, to nothing'}, {'blast', 'Blasts Off', 'Into the sky, to a twinkle'}, {'flat', 'Is Flattened', 'And then dissolves'}, {'beam', 'Is Beamed Up', 'Thin as a ray, and upward'}, {'into', 'Is Absorbed', 'Into whoever killed it'}, {'tv', 'Switches Off', 'Like an old television'}, {'spin', 'Spins Away', 'Round and round, smaller and smaller'}, {'pop', 'Pops', 'It swells, and pops'}, {'cut', 'Is Cut In Two', 'The top half slides off'}, {'shake', 'Shakes And Fades', 'Red, shaking, slowly gone'}, {'lines', 'Shakes And Crumbles', 'Red, shaking, gone from the top down'}}
local GO = names(M.GOES)
local ASIDE = names(M.ASIDES)
local BLOW = {[0] = 'burn', 'freeze', 'torn2', 'stone', 'struck', 'wash', 'souls', 'portal'}      -- (what each element does; anything else: drifting lights)
local LOOKS = {}
local FIXED = {shape = true, surface = true, color = true, move = true, ends = true, body = true, bcol = true, avatar = true, pose = true, guard = true, random = true, bare = true, plates = true, go = true, ptint = true}
for _, q in ipairs(M.FALLEN) do LOOKS[q[1]] = q[4] end
for _, q in ipairs(M.DEATHS) do q[4].way = q[4].way or 'set'; LOOKS['x' .. q[1]] = q[4] end
local RULE, BY_STATUS = {}, {}
for _, q in ipairs(M.RULES) do RULE[q[1]] = q; for _, s in ipairs(q[4] or {}) do BY_STATUS[s] = q[1] end end
-- the ones that come with something on the model: what, its color, how strong, and whether that's all there is
local BODIED = {petrify = {'stone', 'own', 100, true}, stoneskin = {'stone', 'own', 45}, burn = {'magma', 'own', 80, true}, frost = {'snow', 'own', 90, true}, shock = {'bolt', 'own', 80, true}, drown = {'water', 'own', 80, true}, poison = {'slime', 'own', 60},
    terror = {'ghostly', 'own', 90}, doom = {'shadow', 'own', 80}, curse = {'shadow', 'red', 70}, gravity = {'shadow', 'own', 50}, charm = {'hearts', 'own', 90}, spikes = {'elem', 'own', 60}, aquaveil = {'water', 'own', 50}, invincible = {'gold', 'own', 90},
    perfectdodge = {'holo', 'own', 80}, mightystrikes = {'fire', 'own', 70}, bloodweapon = {'blood', 'own', 90}, manafont = {'bolt', 'own', 80}, innerstrength = {'gold', 'own', 70}, overdrive = {'machine', 'orange', 90}, mikage = {'shadow', 'blue', 60}, mijin = {'fire', 'own', 100},
    migawari = {'wood', 'own', 80}, chainspell = {'rainbow', 'own', 60}, benediction = {'holy', 'own', 90}, soulvoice = {'glitter', 'own', 100}, meikyo = {'glitter', 'pink', 100}, astralflow = {'night', 'own', 70}, azurelore = {'water', 'own', 90}, tabularasa = {'runes', 'own', 90}, trance = {'rainbow', 'own', 60},
    soulenslave = {'blood', 'purple', 80}, defender = {'scales', 'own', 60}, sentinel = {'silver', 'own', 70}, silence = {'gray', 'own', 80}, amnesia = {'gray', 'own', 80}, liement = {'rainbow', 'own', 60}, sforzo = {'rainbow', 'own', 80}, fealty = {'holy', 'own', 60}, h_raise = {'holy', 'own', 90},
    subterfuge = {'ghostly', 'purple', 80}, stymie = {'hearts', 'own', 70}, heady = {'machine', 'own', 90}, wildcard = {'glitter', 'gold', 100}, phalanx = {'crystal', 'blue', 50}, bolster = {'glow', 'green', 80}, embolden = {'runes', 'own', 80}, h_magic = {'glow', 'elem', 70}}
-- every other status, and every ability that leaves none: shieldlist.txt, only read as words. 'bf:' and its status, 'ja:' and its ability. All of them off until you say so
M.EVERY, M.BY_JOB = {}, {}                               -- group -> {rule ...}; job -> {rule ...}
local BY_JA = {}
for _, q in ipairs(M.RULES) do if q[8] and q[8].ja then BY_JA[q[8].ja] = q[1] end end
do
    local f = io.open(HERE .. 'shieldlist.txt', 'r')
    local JOBS = {}
    for j in ('WAR MNK WHM BLM RDM THF PLD DRK BST BRD RNG SAM NIN DRG SMN BLU COR PUP DNC SCH GEO RUN'):gmatch('%a+') do JOBS[j] = true end
    local function put(g, q) local t = JOBS[g] and M.BY_JOB or M.EVERY; t[g] = t[g] or {}; if not t[g][q[1]] then t[g][q[1]] = true; t[g][#t[g] + 1] = q end end
    if f then
        for s in f:lines() do
            s = s:gsub('\r', '')
            local kind, g, ids, name, look = s:match('^(%l+)|(%w+)|([%d,]+)|([^|]+)|([%l,]+)$')
            local key = s:match('^rule|%w+|([%w_:]+)$')
            if kind == 'bf' or kind == 'ja' then
                local l, v = {}, {}
                for n in ids:gmatch('%d+') do l[#l + 1] = tonumber(n) end
                for w in look:gmatch('%l+') do v[#v + 1] = w end
                key = kind .. ':' .. l[1]
                if not RULE[key] and SHAPE[v[1]] and SURF[v[2]] and COL[v[3]] and MOVE[v[4]] and END[v[5]] then
                    local q = {key, name, kind, kind == 'bf' and l or nil, kind == 'bf' and l[1] or nil, false, {v[1], v[2], v[3], v[4], v[5], g == 'ail' and 'both' or 'party', kind == 'ja' and 'once' or WHEN[v[6]] and v[6] or 'ends'}, {secs = 3, ja = kind == 'ja' and l[1] or nil}}
                    RULE[key] = q
                    if v[7] and v[7] ~= 'none' and BODY[v[7]] then BODIED[key] = {v[7], 'own', 80, v[8] == 'only'} end
                    if kind == 'ja' then BY_JA[l[1]] = BY_JA[l[1]] or key end
                end
                if RULE[key] then put(g, RULE[key]) end
            elseif key and RULE[key] then put(s:match('^rule|(%w+)|'), RULE[key]) end
        end
        f:close()
    end
    for _, t in ipairs({M.EVERY, M.BY_JOB}) do for _, l in pairs(t) do table.sort(l, function(a, b) return a[2] < b[2] end) end end
end
local function ready(o)                                  -- the ones with a status to look for: those it comes with, and every other you've turned on
    local l = {}
    for _, q in ipairs(M.RULES) do if q[4] then l[#l + 1] = q end end
    for k, u in pairs(M.set(o).by) do if k:sub(1, 3) == 'bf:' and RULE[k] then l[#l + 1] = RULE[k] end end
    return l
end
local STATUS_EL = {[100] = 0, [101] = 1, [102] = 2, [103] = 3, [104] = 4, [105] = 5, [34] = 0, [35] = 1, [38] = 4, [173] = 7}

---- your choices: o.shields = {on, most, words, by = {rule -> its look}}. A rule you haven't touched isn't in it
local LEAVES_ON
local function leaves(key)                               -- does that spell leave a status? (it stays up for as long as it's there, then)
    if key:sub(1, 3) ~= 'sp:' then return false end
    if not LEAVES_ON then
        LEAVES_ON = {}
        for _, sp in pairs(res.spells) do if (tonumber(sp.status) or 0) > 0 then local k = G.norm(sp.en); LEAVES_ON['sp:' .. (G.moves[k] or k)] = true end end
    end
    return LEAVES_ON[key] or false
end
local function made(key)                                 -- as it comes
    local q = RULE[key]
    local l, more = q and q[7] or {'dome', 'hex', 'elem', 'up', 'fade', 'party', 'once'}, q and q[8] or {}
    return {on = q and q[6] or false, shape = l[1], surface = l[2], color = l[3], move = l[4], ends = l[5], who = l[6], when = not q and leaves(key) and 'faint' or l[7], size = more.size or 100, tall = 100, power = 100, turn = more.turn or 100, tile = 100, secs = more.secs or 4,
        plates = more.plates or 6, number = more.number or false, icon = q and q[3] == 'ja' or false, crack = more.crack or false, sink = more.sink or false, wave = false, random = false,
        avatar = more.avatar or 'none', asize = more.asize or 100, asecs = 4, flames = true, pose = more.pose or 'attack', form = 'side', fight = 'vee', gap = 100, act = 'mimic', calm_too = false, crowd = 16,
        gone = more.gone or false, glast = 0, late = false, go = more.go or 'melt', ptint = 'own', adist = more.adist or 100, aside = more.aside or 'beyond', dist = 100, swait = 0, snd = key:sub(1, 2) == 'x_' and 'auto' or 'none', snde = 'none', mixin = 0, also = '', sndl = '', up = 0, side = 0, pace = 100, start = 'now', gwait = more.gwait or 0, way = more.way or 'set', guard = 'phoenix', lean = 100, body = BODIED[key] and BODIED[key][1] or 'none', bcol = BODIED[key] and BODIED[key][2] or 'own', bpow = BODIED[key] and BODIED[key][3] or 100, bare = more.bare or BODIED[key] and BODIED[key][4] or false}
end
local function dressed(key, look)                        -- a whole look, on a rule: all of it but whether it's on
    local u = made(key)
    for k, v in pairs(LOOKS[look] or {}) do u[k] = v end
    u.body, u.bare = (LOOKS[look] or {}).body or 'none', (LOOKS[look] or {}).bare or false
    return u
end
local plain = {}
local function mend(u, d)
    for k, v in pairs(d) do if type(u[k]) ~= type(v) then u[k] = v end end
    local function one(k, l) if not l[u[k]] then u[k] = d[k] end end
    one('shape', SHAPE); one('surface', SURF); one('color', COL); one('move', MOVE); one('ends', END); one('who', WHO); one('when', WHEN); one('form', FORM); one('fight', FORM); one('act', ACT); one('pose', POSE); u.gap = U.clamp(u.gap, 50, 200)
    if u.avatar ~= 'none' and u.avatar ~= 'elem' and not AVATAR[u.avatar] then u.avatar = d.avatar end
    if not AVATAR[u.guard] then u.guard = d.guard end
    u.lean = U.clamp(u.lean, 0, 150)
    u.gwait, u.glast = U.clamp(u.gwait, 0, 6), U.clamp(u.glast, 0, 6)
    u.pace = U.clamp(u.pace, 50, 250); if u.start ~= 'falls' then u.start = 'now' end
    if not GO[u.go] then u.go = 'melt' end
    if not ASIDE[u.aside] then u.aside = 'beyond' end
    if u.avatar == 'odin' and u.gwait == 1.5 and u.secs == 3.7 then u.pose, u.gwait, u.secs, u.adist = 'kiss', 2.2, 5.1, 100 end      -- (kept from before they did all of it)
    if u.avatar == 'odin' and (u.gwait == 3.55 and u.secs == 6.4 or u.gwait == 4.4 and u.secs == 7.4) then u.gwait, u.secs = 2.2, 5.1 end      -- (the game takes the body away about 5.4 seconds after the blow: all of it is over by then)
    if u.avatar == 'none' and u.go == 'cut' and u.secs == 2.0 then u.secs = 3.0 end
    if u.avatar == 'bahamut' and u.pose == 'attack' and u.gwait == 1.9 and u.secs == 3.3 then u.pose, u.gwait, u.secs, u.adist, u.bare = 'kiss', 3.2, 5.4, 100, true end
    if u.shape == 'toss' and u.gwait == 1.35 then u.gwait, u.glast, u.secs = 3.35, 1.0, 5.3 end
    if u.avatar == 'shiva' and u.pose == 'kiss' and u.shape == 'crystal' and (u.swait == 1.9 and u.gwait == 3.42 or u.swait == 3.92 and u.gwait == 5.27) then u.shape, u.swait, u.gwait, u.secs, u.adist, u.aside = 'berg', 3.62, 4.97, 5.06, 100, 'corner' end      -- (kept from before she did the game's own)
    if u.avatar == 'shiva' and u.pose == 'kiss' and u.swait == 3.0 and u.gwait == 4.72 then u.swait, u.gwait, u.secs = 3.62, 4.97, 5.06 end      -- (and from before she snapped it away)
    if u.pose == 'snap' and u.avatar ~= 'shiva' then u.pose = 'kiss' end
    u.adist, u.dist, u.swait = U.clamp(u.adist, 50, 400), U.clamp(u.dist, 50, 400), U.clamp(u.swait, 0, 6)
    if SND and not SND.fine(u.snd) then u.snd = d.snd end
    u.mixin, u.up, u.side = U.clamp(tonumber(u.mixin) or 0, 0, 100), U.clamp(tonumber(u.up) or 0, -3, 8), U.clamp(tonumber(u.side) or 0, -6, 6)
    if SND and (not SND.fine(u.snde) or u.snde == 'auto') then u.snde = 'none' end
    if u.ptint ~= 'own' and not COL[u.ptint] then u.ptint = 'own' end
    if u.way ~= 'blow' and u.way ~= 'mix' then u.way = 'set' end
    if u.body ~= 'elem' and not BODY[u.body] then u.body = d.body end
    if u.bcol ~= 'own' and not COL[u.bcol] then u.bcol = d.bcol end
    u.bpow = U.clamp(u.bpow, 10, 100)
    u.asize, u.asecs = U.clamp(u.asize, 40, 250), U.clamp(u.asecs, 2, 12)
    u.size, u.tall, u.power, u.turn, u.tile, u.secs = U.clamp(u.size, 50, 250), U.clamp(u.tall, 50, 200), U.clamp(u.power, 20, 100), U.clamp(u.turn, 0, 400), U.clamp(u.tile, 50, 300), U.clamp(u.secs, 0.5, 15)
    if not ({[4] = 1, [6] = 1, [8] = 1, [16] = 1})[u.crowd] then u.crowd = 16 end
    if not ({[1] = 1, [2] = 1, [3] = 1, [4] = 1, [6] = 1, [8] = 1})[u.plates] then u.plates = 6 end
    return u
end
local function ours(u, me) return me and u.who ~= 'foes' or not me and u.who ~= 'me' and u.who ~= 'foes' end      -- for you, or one of your party
local function theirs(u, target) return u.who == 'foes' or u.who == 'both' or target and u.who == 'all' end           -- for a monster (or anybody else you target)
local seen_set
function M.set(o)
    if type(o.shields) ~= 'table' then o.shields = {} end
    local s = o.shields
    if s ~= seen_set or M.recheck then
        seen_set, M.recheck = s, nil
        if s.on == nil then s.on = true end
        if s.kills == nil then s.kills = s.on end            -- (kills and the fallen: a switch of their own)
        if s.words == nil then s.words = true end
        if s.names == nil then s.names = true end
        if s.still == nil then s.still = true end
        if s.slump == nil then s.slump = true end
        if s.xiris == nil then s.xiris = true end            -- (the body itself, with XIris: xiris.lua)
        if s.statue == nil then s.statue = true end
        if s.seize == nil then s.seize = true end
        if s.odin == nil then s.odin = true end
        if s.sounds == nil then s.sounds = true end
        s.volume = U.clamp(tonumber(s.volume) or 50, 5, 100)
        s.most = U.clamp(tonumber(s.most) or 2, 1, 12)
        if type(s.by) ~= 'table' then s.by = {} end
        if (tonumber(s.made) or 0) < 40 then             -- (what came with it before, and wasn't your own choice: as it is now)
            s.made = 40
            local p, q = s.by.paralyze, s.by.stun
            if type(p) == 'table' and p.bare and p.body == 'static' and p.shape == 'shell' then local on = p.on; s.by.paralyze = made('paralyze'); s.by.paralyze.on = on end
            if type(q) == 'table' and q.shape == 'crown' and q.surface == 'stars' then local on = q.on; s.by.stun = made('stun'); s.by.stun.on = on end
            for k, u in pairs(s.by) do if type(u) == 'table' and u.when == 'once' and leaves(k) then u.when = 'faint' end end
        end
        if s.made < 41 then s.made = 41; local b = s.by.blind; if type(b) == 'table' and (b.shape == 'bubble' or b.bare and b.body == 'shadow') then local on = b.on; s.by.blind = made('blind'); s.by.blind.on = on end end      -- (blinded: over their eyes now)
        if s.made < 42 then s.made = 42; local b = s.by.bind; if type(b) == 'table' and b.shape == 'cage' and b.surface == 'chain' then local on = b.on; s.by.bind = made('bind'); s.by.bind.on = on end end      -- (bound: the game's own hold)
        if s.made < 43 then s.made = 43; local b = s.by.bind; if type(b) == 'table' and b.shape == 'hold' and b.surface == 'stars' then local on = b.on; s.by.bind = made('bind'); s.by.bind.on = on end end      -- (the one from the Throne Room)
        if s.made < 44 then      -- (sparks on their very skin, with the needle's bands; and the pull of Subduction)
            s.made = 44
            local p, g = s.by.paralyze, s.by.gravity
            if type(p) == 'table' and p.shape == 'sparks' and p.surface == 'lightning' then p.shape = 'jolt' end
            if type(g) == 'table' and g.shape == 'discs' and g.surface == 'nebula' then local on = g.on; s.by.gravity = made('gravity'); s.by.gravity.on = on end
        end
        if s.made < 45 then s.made = 45; s.occ = nil end      -- (Occultation's correction had grown to 3 too many)
        for k, u in pairs(s.by) do if type(u) ~= 'table' or type(k) ~= 'string' or not RULE[k] and k:sub(1, 3) ~= 'sp:' then s.by[k] = nil else mend(u, made(k)) end end
        if o.holo and o.holo.shell == false and not s.old then for _, k in ipairs({'stoneskin', 'shadows'}) do s.by[k] = s.by[k] or made(k); s.by[k].on = false end end      -- (its Shield Shell was off)
        s.old = true
        if not s.images then s.images = true; if s.by.shadows and s.by.shadows.shape == 'plates' then s.by.shadows.shape = 'images' end end      -- (once: your shadows are images of you now)
        if not s.beasts then      -- (once, for the two that were touched already and still looked as they came)
            s.beasts = true
            for k, was in pairs({defender = 'shell', spiritsurge = 'wings'}) do local u = s.by[k]; if u and u.shape == was then local on, d = u.on, made(k); d.on = on; s.by[k] = d end end
        end
        if not s.foes then      -- (once: enfeebles are for monsters too, and what only showed at its start and end stays up)
            s.foes = true
            if s.by.slow and s.by.slow.who == 'party' then s.by.slow.who = 'both' end
            for k, u in pairs(s.by) do if RULE[k] and u.when == 'ends' then u.when = made(k).when end end
        end
        if not s.halo then s.halo = true; if s.by.reraise then local on, d = s.by.reraise.on, made('reraise'); s.by.reraise = d; d.on = on or d.on end end      -- (once: Reraise is a halo now)
    end
    return s
end
local hush, still_ = nil, setmetatable({}, {__mode = 'k'})
function M.look(o, key)                                  -- a rule's look, as it is now
    local u = M.set(o).by[key]
    if not u then plain[key] = plain[key] or made(key); u = plain[key] end
    if hush and u.on then                                 -- (one of the two switches is off: none of its own, as it plays)
        local c = key:sub(1, 2)
        if hush[(c == 'x_' or c == 'k_') and 2 or 1] then local v = still_[u]; if not v then v = setmetatable({on = false}, {__index = u}); still_[u] = v end return v end
    end
    return u
end
function M.fresh(key) return made(key) end
M.dressed = dressed
function M.put(o, key, k, v)
    local s = M.set(o)
    if not s.by[key] then s.by[key] = made(key) end
    s.by[key][k] = v
    if s.by[key].way ~= 'set' and FIXED[k] then s.by[key].way = 'set' end      -- (changed by hand: it's that look now, whatever the blow)
    if k == 'shape' or k == 'surface' or k == 'move' or k == 'ends' or k == 'plates' or k == 'color' and key:sub(1, 2) ~= 'x_' then s.by[key].bare, s.by[key].late = false, false end      -- (something round it was asked for)
end
function M.any(o)
    local s = M.set(o)
    if not s.on and not s.kills then return false end
    local function live_(k) k = k:sub(1, 2); return (k == 'x_' or k == 'k_') and s.kills or k ~= 'x_' and k ~= 'k_' and s.on end
    for _, q in ipairs(M.RULES) do if live_(q[1]) and M.look(o, q[1]).on then return true end end
    for k, u in pairs(s.by) do if u.on and live_(k) then return true end end
    return false
end
function M.name(key) return RULE[key] and RULE[key][2] or (M.spells()[key] or {})[2] or key:sub(4) end
-- a look of its own each time
local SPARE = {'blue', 'cyan', 'green', 'gold', 'amber', 'orange', 'red', 'pink', 'purple', 'white', 'aurora', 'sunset', 'rainbow', 'holo', 'ember', 'ocean'}
local function roll(u)
    local v = {}
    for k, x in pairs(u) do v[k] = x end
    local sh
    repeat sh = M.SHAPES[math.random(#M.SHAPES)][1] until not PIC[sh]
    v.guard = M.AVATARS[math.random(#M.AVATARS)][1]
    v.shape, v.surface, v.color, v.move, v.ends = sh, M.SURFACES[math.random(#M.SURFACES)][1], SPARE[math.random(#SPARE)], M.MOVES[math.random(#M.MOVES)][1], M.ENDS[math.random(#M.ENDS)][1]
    return v
end
M.roll = roll

---- every spell and Blue Magic move there's a ring for can have one: 'sp:' and its name, as letters only
local spells
function M.spells()
    if not spells then
        spells = {}
        for _, q in ipairs(G.themes()) do if q[1]:match('^%a%a:') and q[3] ~= 'skill' and q[3] ~= 'jobs' then spells['sp:' .. G.norm(q[1]:sub(4))] = q end end
    end
    return spells
end

---- drawing one
local str, now, count, risen, calm = 1, 0, 0, 0, 0
local MOST = 24                                         -- (all of them together, whoever has them)
local function way(m, at)                                -- which way `at` is from m, clockwise from north; nil: where m faces
    if at and at.x and m.x and (at.x ~= m.x or at.y ~= m.y) then return math.deg(math.atan2(at.x - m.x, at.y - m.y)) end
    return 90 + math.deg(m.facing or 0)
end
-- a: {u = its look, up, age, part, crack, k, from, ago, ending, el, plates, nth}
local TOP = {berg = 1.75, crystal = 1.12, pyramid = 1.22, cube = 1.06, hourglass = 1.12, tornado = 1.18, helix = 1.1, images = 1.0, halo = 1.15, wings = 1.15, dragon = 1.3, phoenix = 1.5, turtle = 0.95}      -- (how high each one's top is)
local MANY = {plates = 'Shields', cage = 'Ribbons', petals = 'Petals', helix = 'Bands', swords = 'Swords', images = 'Images', sils = 'Silhouettes', aura = 'Bands', clocks = 'Clocks'}
for k, v in pairs(FLOATS) do MANY[k] = v end
MANY.torn2, MANY.murk, MANY.hold, MANY.circle, MANY.numb, MANY.needle, MANY.pull = nil, nil, nil, nil, nil, nil, nil
local REAL = {berg = 'cyan', sparks = 'blue', jolt = 'blue', stuns = 'gold'}         -- (the color that leaves them as they are in the game)
for k, v in pairs({crown = 1.38, gem = 1.3, egg = 1.12, tower = 1.15, planet = 1.0, spire = 1.32, lotus = 1.15, notes = 1.2, hearts = 1.2, bubbles = 1.2, chick = 1.05, sheep = 1.05, rabbit = 1.05, crab = 1.05, moogle = 1.05, zzz = 1.25, shooting = 1.2, snow = 1.15, leaves = 1.15}) do TOP[k] = v end
---- emotes: you do one, they keep how it looked (data/emotes/<you>_<emote>.lem), and do it by themselves later
local OWN = {next = 0, got = {}}                         -- (your own picture: keep_own, below)
M.own = OWN
local EMO = {have = {}, who = nil, sent = '', at = 0}
M.emo = EMO
local function emote_file(e) return HERE .. 'data/emotes/' .. (EMO.who or '') .. '_' .. e .. '.lem' end
function EMO.look(name)                                  -- which ones they know
    if EMO.who == name then return end
    EMO.who, EMO.have, EMO.sent = name, {}, ''
    for _, q in ipairs(M.EMOTES) do local f = io.open(emote_file(q[1]), 'rb'); if f then f:close(); EMO.have[q[1]] = true end end
end
function EMO.deal()                                      -- three of them at a time, others each time a fight starts
    local l = {}
    for _, q in ipairs(M.EMOTES) do if EMO.have[q[1]] then l[#l + 1] = q[1] end end
    while #l > 3 do table.remove(l, math.random(#l)) end
    local s = table.concat(l, ',')
    if s ~= EMO.sent and X.dll.clips then EMO.sent = s; for i = 1, 3 do l[i] = l[i] and emote_file(l[i]) or '' end X.dll.clips(l[1], l[2], l[3]) end
    return s ~= ''
end
function EMO.teach(p, q)
    if not X.dll.teach then return end
    if EMO.now then return end
    if X.keeping then X.dll.teach('stop') end
    if p.status ~= 0 then EMO.say = 'Only while you stand still, out of combat'; return end
    pcall(windower.create_dir, HERE .. 'data'); pcall(windower.create_dir, HERE .. 'data/emotes')
    OWN.say = nil; EMO.now, EMO.at, EMO.going, EMO.say = q, os.clock(), false, 'Teaching ' .. q[2] .. ' ...'
    windower.send_command('input /' .. q[1] .. ' motion')
end
function EMO.step(me)                                    -- while they watch. -> true: nothing else of yours is drawn
    local q = EMO.now
    if not q then return false end
    local t = now - EMO.at
    if t < 0 or t > 9 then X.dll.teach('stop'); EMO.now, EMO.say = nil, 'That didn\'t work. Try again'; return false end
    if not EMO.going and t > 0.35 then EMO.going = true; X.dll.teach(me.index, emote_file(q[1])) end
    if EMO.going then
        local s = X.dll.teach()
        local n = tonumber(s:match('^rec (%d+)'))
        if n then EMO.say = ('Teaching %s: %d%%'):format(q[2], n / 60 * 100) end
        if s == 'done' then EMO.now, EMO.have[q[1]], EMO.sent, EMO.say = nil, true, '', 'They know ' .. q[2] .. ' now'; EMO.deal(); I.snd(false)
        elseif s:match('^bad') then EMO.now, EMO.say = nil, 'That didn\'t work: ' .. s:sub(5); return false end
    end
    return true
end
local stance = {}                                        -- (id -> how far they are from how they stand to how they fight, 0-1)
local function stands(m, a)
    if a.fight ~= nil then return a.fight and 1 or 0 end  -- (the settings show one or the other)
    local w, want = stance[m.id or m.index], m.status == 1 and 1 or 0
    if w and want == 1 and w[1] == 0 and m.name == EMO.who then EMO.sent = '' end      -- (a fight starts: another hand of emotes)
    if not w or now < w[2] or now - w[2] > 1 then w = {want, now}; stance[m.id or m.index] = w end
    local step = (now - w[2]) / 0.7; w[2] = now
    w[1] = w[1] < want and math.min(want, w[1] + step) or math.max(want, w[1] - step)
    return w[1]
end
local function act_for(m, a, u, part)
    if a.fight == nil and not u.calm_too and part < 0.5 then return 1 end
    local n = ACT[u.act]
    if n == 5 and (m.name ~= EMO.who or not EMO.deal()) then return 1 end      -- (yours only: nobody else taught them)
    return n
end
local tops = {}                                          -- index -> {how tall, when}: the game's own height of each model, gone over to smoothly (some poses are taller)
local function high_of(m)
    if m.spawn_type ~= 16 and not (m.name and I.O.dup_look(m.name)) then return nil end      -- (people as themselves: by their width, as before)
    local ok, h
    if m.spawn_type == 16 then                           -- (a monster's: from standing still, where its name is. The game makes it half as tall again in a fight. Its back is a little lower)
        ok, h = pcall(I.O.mob_up, {name = m.name, index = m.index, size = m.model_size})
        h = ok and tonumber(h) and (h - 0.3) * 0.9 or nil
    else
        local model = tonumber((I.O.dup_look(m.name) or ''):match('%d+'))      -- (as they stand: some have a box three times as tall in a fight)
        h = model and G.stands and G.stands(m, model)
        if not h then ok, h = pcall(I.O.game_h, m.index); h = ok and tonumber(h) or nil end
    end
    if not h or h < 0.2 or h > 30 then return nil end
    local t = tops[m.index]
    if not t or now < t[2] or now - t[2] > 2 then t = {h, now}; tops[m.index] = t end
    t[1] = t[1] + (h - t[1]) * math.min(1, (now - t[2]) * 3); t[2] = now
    return t[1]
end
local function shield_at(u, ...)                          -- (moved to where you dragged it)
    if X.dll.place and ((u.up or 0) ~= 0 or (u.side or 0) ~= 0) then X.dll.place(u.up, u.side) end
    X.dll.shield(...)
end
-- where a monster's eyes are: in its model's file, the spot the game hangs Blind on. The helper looks it up (head); nap: how far asleep it is, and so how far they're shut
local NAP = {}
local AHRIMAN = {['ROM/4/106.DAT'] = true}
local function head(m, nap)
    if not X.dll.head or not G.face then return end
    local path, scale = G.face(m)
    if path then X.dll.head(m.index, path, m.status == 1 and 1 or 0, scale, way(m), nap or NAP[m.index] or 0, AHRIMAN[path:match('ROM%d*/%d+/%d+%.DAT$') or ''] and 1 or 0) end
end
local function draw(m, a)
    if count >= MOST or a.k <= 0.02 and not a.teach then return end
    count = count + 1
    local u, person = a.u, m.spawn_type ~= 16
    local r = math.max(person and 0.52 or 0.4, person and math.min(G.radius(m), 1.1) or G.radius(m)) * (person and 1.38 or 1.2) * (u.size / 100) * (1 + 0.13 * (a.nth or 0) / (1 + 0.07 * (a.nth or 0)))      -- (one round the other: the more there are, the closer together)
    local h0 = high_of(m)
    local tall = (h0 and U.clamp(h0 * (FLOATS[u.shape] and 1 or 1.12), 0.7, 14) or person and U.clamp(r * 2.45, 1.5, 6) or U.clamp(r * 1.6, 1.8, 11)) * u.tall / 100
    if u.bare and (u.body ~= 'none' or u.gone) and X.dll.skin and not a.teach and X.dll.skin() ~= 'no' then      -- (only the model: nothing round it)
        count = count - 1
        return r, tall, G.rgb(M.COLORS[COL[u.color]][3] or ELEMENT[a.el or -1] or {120, 200, 255}, 255)
    end
    local shape, n = u.shape, a.plates or u.plates
    if PIC[shape] then                            -- (their own picture. Where the helper can't, floating shields)
        if X.dll.images and X.dll.images() == 'no' then shape = 'plates' else n = math.min(u.crowd, n) end
    end
    if PIC[shape] and not a.teach and X.dll.view and X.dll.view(m.index) == 'none' and not (m.name == OWN.who and (OWN.got[1] or OWN.got[2])) then
        -- others stand in them, and there's no clean picture to show instead: shields of light, as many. (What's cut out is still looked at, unseen, to know when it's clear again)
        shield_at(u, m.index, SHAPE.images, PICS .. 'hex.png', 0, r, tall, 1, 1, 0, 0, 0.003, 0, 9, 1, 0, 0, 1, 1, PICS, G.rgb({120, 180, 255}, 255))
        shape = 'plates'
    end
    local pic, moves, sink = PICS .. u.surface .. '.png', MOVE[u.move] - 1, u.sink
    local part, crack, ago, tile = a.part or 1, a.crack or 0, a.ago or 10, M.SURFACES[SURF[u.surface]][3] * u.tile / 100
    local over = nil                                     -- (how high their name is)
    if PETS[shape] then pic, moves, sink = PICS .. 'pets/' .. shape, 0, false; tile = ((m.status == 2 or m.status == 3) and 1 or 2) + (tints(shape) and u.ptint ~= 'own' and 10 or 0) end
    if REAL[shape] then pic, moves, sink, tile = PICS .. 'game/' .. shape, 0, false, u.color ~= REAL[shape] and 12 or 2 end
    if shape == 'torn2' then pic, moves, sink, r = PICS .. 'game/tornado2', 0, false, U.clamp(tall / 3.7, 0.4, 5) end      -- (how big: a little more than the game would make it)
    if shape == 'murk' or shape == 'zzz' or shape == 'circle' or shape == 'sparks' or shape == 'jolt' then head(m) end
    if shape == 'toss' then pic = PICS .. 'pets' end      -- (lying there, or on their feet: how high they float)
    if shape == 'guard' then
        local w = LEANS[u.guard] or {28, 0.8}
        shield_at(u, m.index, SHAPE.guard, PICS .. 'avatars/' .. u.guard, 0, r, 2.16 * w[2] * u.size / 100 * u.tall / 100, a.up, math.max(0, a.age), 1, 0, U.clamp(a.k * str * u.power / 100, 0, 1), 0, w[1] * u.lean / 100, u.dist / 100, a.ending or 0, 0.4, 1, 0, PICS, unpack((function()
            local q, l = M.AVATARS[AVATAR[u.guard]], {}
            for i = 4, #q do l[#l + 1] = G.rgb(q[i], 255) end
            return l
        end)()))
        return r, tall, G.rgb(M.AVATARS[AVATAR[u.guard]][4], 255)
    end
    if shape == 'phoenix' then pic, moves, sink = PICS .. 'avatars/phoenix', 0, u.flames end
    if PIC[shape] then                            -- (as tall as they are, so nothing over their head is copied with them)
        -- (the height from standing still: in a fight the game makes it taller, and the stars over their name were inside it)
        local O = I.O
        local ok, nh = pcall(O.name_h, {index = m.index, name = m.name, race = m.race})
        nh = ok and tonumber(nh) or nil
        if nh and nh > 2.6 and not (m.name and O.dup_look(m.name)) and m.spawn_type ~= 16 then nh = 2.2 end      -- (loaded mid-fight: their standing height isn't known yet, and nobody is that tall)
        local h = nh and m.name and O.dup_look(m.name) and O.raw_h[m.index] or nh or O.game_h(m.index)
        tall, over = h and h > 0.3 and U.clamp(h * 1.03 + 0.05, 0.5, 5) or 2.2, nh and nh < 4.9 and nh or 0
        part, crack, ago, tile = stands(m, a), ((FORM[u.form] - 1) * 10 + FORM[u.fight] - 1) / 100, u.gap / 100, 1 + math.rad(way(m)) % (2 * math.pi)      -- (how they stand, how far out, and which way they face)
        moves = shape == 'aura' and 0 or a.teach and 0 or act_for(m, a, u, part) - 1
        if a.teach then tall = tall * 1.3 end            -- (room for their arms)
    end
    local tinted = tints(shape) and u.ptint ~= 'own'
    local c, cols = M.COLORS[COL[tinted and u.ptint or u.color]], {}
    if (tinted and u.ptint or u.color) == 'elem' then cols[1] = G.rgb(ELEMENT[a.el or -1] or {120, 200, 255}, 255) else for i = 3, #c do cols[#cols + 1] = G.rgb(c[i], 255) end end
    shield_at(u, m.index, SHAPE[shape], pic, moves, r, tall, a.up, math.max(0, a.age), U.clamp(part, 0, 1), sink and 1 or 0, U.clamp(a.k * str * u.power / 100, 0, 1), U.clamp(crack, 0, 1),
        PIC[shape] and (a.lost or 9) or (shape == 'wings' or shape == 'dragon' or shape == 'phoenix' or shape == 'turtle' or shape == 'zzz' or shape == 'murk') and 90 + math.deg(m.facing or 0) or a.from or 0, PETS[shape] and u.dist / 100 or U.clamp(ago, 0, 10), (a.ending or 0) + (a.ending == 1 and u.wave and 0.25 or 0), over or (FLOATS[shape] and math.max(0.04, 0.4 * u.turn / 100) or 0.4 * u.turn / 100), tile, n, PICS, unpack(cols))
    return r, tall * (TOP[u.shape] or 1), cols[1]      -- (how high its top is)
end
-- on the bodies themselves: one thing each, the newest
local bodies = {}
local function body(m, u, a, born)
    if u.gone and u.body == 'none' and (u.go == 'shake' or u.go == 'lines') then u = setmetatable({body = 'red', bpow = 100}, {__index = u}) end      -- (those need it)
    if u.body == 'none' or not X.dll.skin then return end
    local b = bodies[m.index]
    if not b or b.born <= born then bodies[m.index] = {u = u, a = a, born = born} end
end
local function bodies_out()
    for i, b in pairs(bodies) do
        local u, a = b.u, b.a
        local what, c, cols = u.body == 'elem' and BODY_OF[a.el or 6] or u.body, u.bcol ~= 'own' and M.COLORS[COL[u.bcol]], {}
        if u.bcol == 'elem' or not c and what == 'glow' and u.body == 'elem' then cols[1] = G.rgb(ELEMENT[a.el or -1] or {120, 200, 255}, 255) elseif c then for j = 3, #c do cols[#cols + 1] = G.rgb(c[j], 255) end end
        local k = a.ending and 1 or u.when == 'faint' and math.max(0.62, a.k) or u.when == 'hit' and math.max(0.45, a.k) or a.k
        if X.xiris then X.xiris.give(i) end
        X.dll.skin(i, BODY[what] - 1, U.clamp(k * u.bpow / 100, 0, 1), U.clamp(a.up or 1, 0, 1), math.max(0, a.age or 9), math.max(0.1, u.turn / 100), HERE .. 'rings/skin/', PICS .. u.surface .. '.png', unpack(cols))
        bodies[i] = nil
    end
end
-- the body itself comes apart, its edges alight. age: since it died
local function bright(c, k) return G.rgb({c[1] + (255 - c[1]) * k, c[2] + (255 - c[2]) * k, c[3] + (255 - c[3]) * k}, 255) end
local LAST, DIED = {}, {}                                -- id -> {when, element} of the last blow; id -> {when, its index, its look, element}
local function melt(m, u, age, el, to)                   -- to: whoever killed it, for the one that goes into them
    if not u.gone or not X.dll.melt or age <= u.gwait then return end
    local c, r = M.COLORS[COL[u.color]], G.radius(m) * 1.1
    local a, b = c[3] or ELEMENT[el or -1] or {120, 200, 255}, c[4] or c[3] or ELEMENT[el or -1] or {120, 200, 255}
    local last = math.max(0.35, u.glast > 0 and math.min(u.glast, u.secs - u.gwait) or u.secs - u.gwait)      -- (glast: only so long, and what's round it stays on)
    local p, go = math.min(1, (age - u.gwait) / last), u.go
    -- (how much of it has come apart by then: some go whole, some come apart on the way)
    if go == 'cut' then to = (math.floor((m.id or 0) % 997) * 7 + math.floor((M.cuts or 0) % 511) * 13 + math.floor((now - age) * 3) * 1103) % 4096 + (m.spawn_type == 16 and (m.hpp or 0) <= 0 and not (DIED[m.id] and DIED[m.id].stands) and 4096 or 0) end      -- (another place, and another way, each time. Dead, and it lies there by then: steep, and through where it lies)
    local gone = p >= 1 and 1 or go == 'melt' and p or go == 'shrink' and p * 0.5 or go == 'into' and p * 0.6 or go == 'spin' and p * 0.4 or go == 'flat' and math.max(0, (p - 0.45) / 0.55) or go == 'cut' and math.max(0, (p - 0.68) / 0.32) or 0
    if X.xiris then X.xiris.give(m.index) end
    X.dll.melt(m.index, gone, HERE .. 'rings/skin/', PICS, r, high_of(m) or U.clamp(r * 1.6, 1.6, 11), age - u.gwait, last, U.clamp(str * u.power / 100, 0, 1), G.rgb(a, 255), bright(b, 0.5), GO[go] - 1, p, to or 0)
end
-- an avatar comes up beyond them, strikes once, and goes. age: since it began. -> false: it's over
local LEAVES = 0.95
-- those asleep sink down where they are, and breathe (the helper's 12). DOZE: id -> {how far down they are, last looked}
local DOZE = {}
local function dozing(o)
    if not X.still or not X.still.asleep or not X.dll.melt then return end
    for id in pairs(D.mobs or {}) do if not DOZE[id] and not DIED[id] and X.still.asleep(id) then DOZE[id] = {0, now} end end
    if X.still.dozes then for id in pairs(X.still.dozes()) do if not DOZE[id] then DOZE[id] = {0, now} end end end
    local n = 0
    for i in pairs(NAP) do NAP[i] = nil end
    for id, z in pairs(DOZE) do
        local m = windower.ffxi.get_mob_by_id(id)
        local dt = U.clamp(now - z[2], 0, 0.2)
        local down = m and not DIED[id] and (m.hpp or 0) > 0 and X.still.asleep(id)
        z[1], z[2] = U.clamp(z[1] + (down and dt / 1.3 or -dt / 0.45), 0, 1), now
        if not m or DIED[id] or (m.hpp or 0) <= 0 or z[1] <= 0 and not down then DOZE[id] = nil
        elseif n < 8 and (m.distance or 1e9) < 2500 and z[1] > 0.01 then
            n = n + 1
            local r = G.radius(m) * 1.1
            if X.xiris then X.xiris.give(m.index) end
            X.dll.melt(m.index, 0, HERE .. 'rings/skin/', PICS, r, high_of(m) or U.clamp(r * 1.6, 1.6, 11), 0, 1, 0, 0xFFFFFFFF, 0xFFFFFFFF, 12, z[1], 0)
            NAP[m.index] = z[1]; head(m, z[1])
        end
    end
end
local function rises(u, el) return M.AVATARS[AVATAR[u.avatar == 'elem' and OF_ELEMENT[el or 6] or u.avatar] or 0] end
local function pose_of(q, u, seed)                       -- what it does now: a number for the helper, and how long that takes
    local h, p = HAS[q[1]] or {}, u.pose or 'attack'
    if p == 'any' then local l = {}; for _, w in ipairs(M.POSES) do if w[1] ~= 'any' and w[1] ~= 'stand' and can(q[1], w[1]) then l[#l + 1] = w[1] end end p = l[math.floor(seed or 0) % math.max(1, #l) + 1] or 'stand' end
    if not can(q[1], p) then p = h[1] and 'attack' or h[6] and 'astral' or 'stand' end
    local n = POSE[p] - 1
    if q[1] == 'shiva' and p == 'kiss' then return 8, 0.5 + h[9] end      -- (she's on her way already as the ice opens)
    if p == 'snap' then n = 7 end
    return n, n == 7 and (q[1] == 'shiva' and 0.9 or 0.5) + (h[9] or 0) or n == 0 and 0 or n <= 3 and 0.9 + (h[n] or 0) or n == 4 and 1.6 + (h[4] or 0) + (h[5] or 0) or 1.3 + (h[6] or 0) + (h[7] or 0) + (h[8] and 0.6 or 0)
end
local function avatar(m, u, el, age, seed)
    if u.avatar == 'none' or age < 0 then return false end
    local q = rises(u, el)
    if not q then return false end
    local does, need = pose_of(q, u, seed)
    local secs = math.max(u.asecs, need)
    if age >= secs + LEAVES then return false end
    if risen >= 2 then return true end                   -- (two at once is plenty)
    risen = risen + 1
    local r = m.spawn_type ~= 16 and math.max(0.52, math.min(G.radius(m), 1.1)) * 1.38 or G.radius(m) * 1.2
    local cols, out = {}, age - secs
    for i = 4, #q do cols[#cols + 1] = G.rgb(q[i], 255) end
    X.dll.shield(m.index, SHAPE.phoenix, PICS .. 'avatars/' .. q[1], q[3], r, 2.16 * u.asize / 100, out > 0 and 1 - out / LEAVES or 1, age, 1, u.flames and 1 or 0, u.power / 100, math.min(1, secs / 20), M.ASIDES[ASIDE[u.aside or 'beyond']][3], (u.adist or 100) / 100, out > 0 and END.rise or 0, 0.4, 1, does, PICS, unpack(cols))
    return true
end
local function digits(m, n, h, out, side, up, k, age, col)
    local s = tostring(n)
    for i = 1, #s do X.dll.sign(m.index, FIELD .. 'n' .. s:sub(i, i) .. '.png', h, out, side + (i - (#s + 1) / 2) * h * 0.7, up, U.clamp(k * str, 0, 1), age, col, 0) end
end
local function tag(m, a, r, tall, col)                   -- its icon over it, and the number
    if not a.words or a.k < 0.05 or a.ending then return end
    local icon = a.u.icon and a.status and I.icon(a.status)
    local n = a.u.number and a.num
    if not icon and not n then return end
    local up, h, to = tall + 0.30 + 0.42 * (a.line or 0) + (a.u.up or 0), 0.36, a.u.side or 0
    local age = math.max(0, a.age - 0.25)
    local k = math.max(0.55, a.k)
    if icon then X.dll.sign(m.index, icon, h, 0.02, to + (n and -h * 0.62 or 0), up, U.clamp(k * str, 0, 1), age, 0xFFFFFFFF, 1) end
    if n then digits(m, n, h * 0.95, 0.02, to + (icon and h * (0.45 + 0.3 * #tostring(n) - 0.15) or 0), up, k, age, col) end
end

---- what it sounds like: only in the window you're playing, and fainter from further off
local function loud(m)
    local S = M.set(M.o)
    if not SND or not S.sounds or not X.here(true) then return nil end
    return S.volume / 100 * U.clamp(1.1 - math.sqrt(m and m.distance or 0) / 45, 0.25, 1)
end
local function sing(m, k) if k and k ~= 'none' and k ~= 'auto' then local v = loud(m); if v then SND.play(k, v) end end end
---- who has what
local live, hits = {}, {}                                -- id -> {rule -> its state}; id -> {when, from whom, element}
local function spring(q) local k = math.min(1, q) - 1; return 1 + 2.4 * k * k * k + 1.4 * k * k end
local function begin(id, key, u, more)
    live[id] = live[id] or {}
    local s = live[id][key]
    if s and not s.out then return s end
    s = {born = now, u = u.random and roll(u) or nil, key = key, hits = 0, rises = now > calm}
    for k, v in pairs(more or {}) do s[k] = v end
    live[id][key] = s
    if s.rises and key:sub(1, 2) ~= 'x_' and u.snd ~= 'none' then sing(windower.ffxi.get_mob_by_id(id), u.snd) end
    return s
end
local EN = {}                                            -- how long each status usually lasts, when that isn't said: no number, no sinking
local function buffs_of(m, id, me)                       -- status -> when it ends (or true)
    local l = {}
    if m.spawn_type == 16 or id > 0x01000000 and not D.pbuffs[id] then
        for s, e in pairs(D.mobs[id] or {}) do if type(e) == 'table' then l[tonumber(s) or 0] = e.end_c or true end end
        return l
    end
    for _, b in ipairs(D.friend_buffs({id = id}, now)) do local e = b.end_c or true; if type(l[b.status]) ~= 'number' then l[b.status] = e end end
    return l
end
-- how many shadows somebody has. Utsusemi says so by its status; Blink (Occultation too) doesn't: that's worked out as it's cast, and counted down with each one lost
local BLINK = {}                                         -- id -> {n, how many are gone, when, last lost, one of Occultation's of your own}
local BLU_GEAR = {[10277] = 13, [10518] = 5, [10536] = 5, [10541] = 8, [10665] = 7, [10745] = 3, [10995] = 3, [11139] = 15, [11239] = 10, [11291] = 15, [11465] = 5, [11466] = 5, [11600] = 4, [14521] = 15, [15060] = 5, [15839] = 2, [15903] = 3, [15975] = 5, [19255] = 5, [20701] = 15, [20707] = 10, [21631] = 10, [21632] = 15, [21633] = 20, [23078] = 15, [23122] = 22, [23301] = 28, [23346] = 10, [23413] = 17, [23457] = 24, [23636] = 33, [23681] = 12, [23933] = 18, [23955] = 25, [24113] = 13, [25507] = 10, [25508] = 15, [25509] = 20, [25510] = 10, [25511] = 11, [25512] = 12, [26014] = 10, [26104] = 10, [26196] = 11, [26654] = 11, [26655] = 13, [26708] = 1, [27100] = 10, [27267] = 15, [27268] = 23, [27358] = 6, [27359] = 8, [27584] = 10, [27822] = 18, [27843] = 20, [27937] = 6, [28146] = 10, [28632] = 5}
local BARE = {}                                          -- your skill without gear, as TimersPlus learned it (only read as data)
local function bare_skill()
    if BARE.t and now - BARE.t < 60 and now >= BARE.t then return BARE.n end
    BARE.t, BARE.n = now, nil
    local p = windower.ffxi.get_player()
    local f = p and p.name and loadfile(HERE .. '../TimersPlus/data/' .. p.name .. '.lua')
    if not f then return end
    setfenv(f, {})
    local ok, d = pcall(f)
    if not ok or type(d) ~= 'table' then return end
    local n = type(d.skill_base) == 'table' and tonumber(d.skill_base.blue_magic) or type(d.naked_skill3) == 'table' and tonumber(d.naked_skill3.blue_magic)
    if n and n > 0 and n < 900 then BARE.n = n end
    return BARE.n
end
local ok_ext, extdata = pcall(require, 'extdata')
local function skill_on(it)                              -- how much Blue Magic skill a piece gives, its augments too
    local d, t = res.item_descriptions and res.item_descriptions[it.id], ''
    if d then t = d.en or d.english or '' end
    if ok_ext and it.extdata then local ok, x = pcall(extdata.decode, it); if ok and type(x) == 'table' and type(x.augments) == 'table' then for _, a in ipairs(x.augments) do t = t .. '\n' .. tostring(a) end end end
    t = t:lower():gsub('"', ''):gsub('%s*%+%s*', '+')
    local n = 0
    for _, w in ipairs({'blue magic skill%+(%d+)', 'blue mag%. skill%+(%d+)', 'blue magic%+(%d+)', 'magic skills%+(%d+)'}) do for v in t:gmatch(w) do n = n + tonumber(v) end end
    return n > 0 and n or not d and BLU_GEAR[it.id] or 0
end
local function blue_skill()                              -- your Blue Magic skill, with what you're wearing right now. (The game's own number can have gear in it already: so not on top of that, if it's known without)
    local p = windower.ffxi.get_player() or {}
    local n = bare_skill() or p.skills and p.skills.blue_magic or 0
    local all = windower.ffxi.get_items() or {}
    for slot, i in pairs(all.equipment or {}) do
        local bag = type(i) == 'number' and i > 0 and not slot:match('_bag$') and all.equipment[slot .. '_bag']
        local it = bag and windower.ffxi.get_items(bag, i)
        if it and it.id and it.id > 0 then n = n + skill_on(it) end
    end
    return n
end
-- (what you wear as it lands can be on its way on or off just then: looked at a few times while it's cast, the most of them counts)
local SKILL = {}
local function look_skill() local ok, n = pcall(blue_skill); if ok and type(n) == 'number' then SKILL[#SKILL + 1] = {os.clock(), n}; while #SKILL > 12 do table.remove(SKILL, 1) end end end
local function best_skill() look_skill(); local n, t = 0, os.clock(); for _, q in ipairs(SKILL) do if t - q[1] < 7 and t >= q[1] then n = math.max(n, q[2]) end end return n end
windower.register_event('outgoing chunk', function(id, d)
    if id == 0x01A and d and #d >= 14 and d:byte(11) == 3 and d:byte(13) + d:byte(14) * 256 == 679 and coroutine and coroutine.schedule then SKILL = {}; for _, t in ipairs({0.3, 0.6, 1, 1.5, 2.2, 3}) do coroutine.schedule(look_skill, t) end end
end)
local function blinks(o, id, spell, by)                  -- one of the spells that give it has landed
    local me = by == (windower.ffxi.get_player() or {}).id
    local n = 2
    if spell == 647 then n = 4 elseif spell == 679 then n = me and math.floor(best_skill() / 50) + (tonumber(o.shields.occ) or 0) or 10 end
    n = U.clamp(n, 2, 20)
    BLINK[id] = {n = n, first = n, gone = 0, t = now, own = me and spell == 679}
end
local function lost_one(id, k)
    local b = BLINK[id]
    if not b then return end
    b.gone, b.last = b.gone + math.max(1, k or 1), now
    if b.gone >= b.n then b.n = b.gone + 1 end      -- (still there: it gave more than was thought)
end
local function shadows_of(id, s)
    if s ~= 36 then return SHADOWS[s] or 1 end
    local b = BLINK[id]
    return b and math.max(1, b.n - b.gone) or 2
end
local function blink_over(o, id)                         -- gone. If the last hit took the last one, now it's known how many there were: remembered for Occultation
    local b = BLINK[id]
    if not b then return end
    BLINK[id] = nil
    if b.own and b.gone > 1 and b.last and now - b.last < 2 then
        local by = U.clamp(b.gone - b.first, -1, 1)      -- (something else may have taken the rest off, or it was cast in other gear: only what's so twice in a row counts, one at a time)
        if by ~= 0 and M.occ_was == by then o.shields.occ, M.occ_was = U.clamp((tonumber(o.shields.occ) or 0) + by, -1, 1), nil else M.occ_was = by end
    end
end
local function rules_for(id, m, me, o)                   -- what this one's buffs put up
    local have = buffs_of(m, id, me)
    if BLINK[id] and not have[36] and now - BLINK[id].t > 2 then blink_over(o, id) end
    local l = live[id]
    for _, q in ipairs(ready(o)) do
        if q[4] then
            local u = M.look(o, q[1])
            local st, e, n
            if u.on and ours(u, me) then for _, s in ipairs(q[4]) do if have[s] then st, e = s, have[s]; if q[1] == 'shadows' then n = math.max(n or 0, shadows_of(id, s)) end end end end
            local s = l and l[q[1]]
            if st then
                s = begin(id, q[1], u, {status = st})
                l = live[id]
                s.status = st
                if type(e) == 'number' then if not s.ends or math.abs(s.ends - e) > 1.5 then s.long = math.max(s.long or 0, e - now) end s.ends = e elseif not (s.ends and now > s.ends - 2) then s.ends = nil end      -- (it can be a moment before it's gone)
                if n and s.n and n < s.n then s.hit = now; s.lost = now end
                s.n = n
            elseif s and not s.out and not s.shown then s.out = now end
        end
    end
    -- a spell of its own that left a buff: it's there for as long as the buff is
    for key, s in pairs(l or {}) do if s.lasts and not s.out and now - s.born > 1.5 then local e = have[s.lasts]; if not e then s.out = now else s.ends = type(e) == 'number' and e or nil end end end
end
local dead = {}
-- monsters that died: how each goes, and that it stays gone until the game takes it away
local DEADLY = {[6] = true, [20] = true, [97] = true, [113] = true, [406] = true, [605] = true, [646] = true}      -- (the game's words for it)
local CHAIN = {[288] = 6, [289] = 7, [290] = 3, [291] = 4, [292] = 1, [293] = 0, [294] = 7, [295] = 0, [296] = 1, [297] = 5, [298] = 6, [299] = 3, [300] = 2, [301] = 4, [767] = 6, [768] = 7}
local function chance(seed, n) local v = math.sin(seed * 12.9898 + 4.1) * 43758.5453; return math.floor((v - math.floor(v)) * n) end      -- 0 .. n-1: the same for the same one
function M.ticked(l, k) return l:find(',' .. k .. ',', 1, true) ~= nil end      -- (',odin,mega,')
function M.tick_it(l, k) if M.ticked(l, k) then l = l:gsub(',' .. k:gsub('%p', '%%%0') .. ',', ',', 1); return l == ',' and '' or l end return (l == '' and ',' or l) .. k .. ',' end
-- now and then another than the one you picked: one of those you ticked, or any
function M.mixed(u, seed)
    if (u.mixin or 0) <= 0 or chance(seed, 100) >= u.mixin then return nil end
    local l = {}
    for i = 3, #M.DEATHS do local k = M.DEATHS[i][1]; if u.also == '' or M.ticked(u.also, k) then l[#l + 1] = k end end
    return l[1 + chance(seed + 77.7, math.max(1, #l))]
end
local function worn(o, key, el, seed)                    -- the look it goes in
    local u = M.look(o, key)
    local other = M.mixed(u, seed)
    if u.way == 'set' and not other then return u.random and roll(u) or nil end
    local name = other or u.way == 'blow' and (BLOW[el or -1] or 'light') or M.DEATHS[3 + math.floor(seed) % (#M.DEATHS - 2)][1]
    local w = dressed(key, 'x' .. name)
    w.size, w.gone, w.look = U.clamp(w.size * u.size / 100, 50, 250), u.gone, name
    w.up, w.side = u.up, u.side
    if u.power < w.power then w.power = u.power end
    return w
end
local function paced(u, by)                              -- as fast as you like it
    if by.pace == 100 then return u end
    local w = {}
    for k, v in pairs(u) do w[k] = v end
    for _, k in ipairs({'secs', 'gwait', 'glast', 'swait'}) do w[k] = w[k] * 100 / by.pace end
    return w
end
local ZAN = {}                                           -- id -> when Odin's own Zantetsuken came at it
local BLADE = 4.6                                        -- (his blade goes through that long after it began: 282/60 s, in the game's own file for it, ROM/185/20)
local FALLS = {}                                         -- id -> {when, yours}: dead, and not on its way down yet
local function dies(id, m, ours_too, by)
    local o = M.o
    if not o or DIED[id] or not M.set(o).kills then return end
    local hit = LAST[id]
    LAST[id] = nil
    if not (ours_too or hit or M.set(o).allkills) or m.spawn_type ~= 16 or not m.index or (m.distance or 1e9) > 2500 then return end
    local key = select(2, X.about(m.name)) and 'x_nm' or 'x_mob'
    local zan = ZAN[id]; ZAN[id] = nil
    if zan and (now - zan > 12 or now < zan or M.set(o).odin == false) then zan = nil end
    if not zan and not M.look(o, key).on then return end
    if not zan and M.look(o, key).start == 'falls' and not FALLS[id] and m.status ~= 2 and m.status ~= 3 then FALLS[id] = {now, hit, by}; return end
    hit, by = hit or FALLS[id] and FALLS[id][2], by or FALLS[id] and FALLS[id][3]
    FALLS[id] = nil
    local el, many = hit and now - hit[1] < 10 and hit[2] or nil, 0
    for _, d in pairs(DIED) do if now - d.t < 2.5 then many = many + 1 end end
    if many >= 24 then return end
    local w = worn(o, key, el, now * 7 + id) or M.look(o, key)
    w = paced(w, M.look(o, key))
    if zan then      -- (he's there himself: only what becomes of it, as his blade goes through)
        w = dressed(key, 'xcut'); w.color, w.look, w.gone, w.avatar, w.bare = 'red', 'odin', true, 'none', true
        w.gwait = U.clamp(BLADE - (now - zan), 0.15, BLADE); w.secs = w.gwait + 2.9
    end
    if many >= 4 then local c = {}; for k, v in pairs(w) do c[k] = v end; c.bare, c.avatar = true, 'none'; w = c end      -- (a whole pack at once: only their bodies)
    local killer = windower.ffxi.get_mob_by_id(by or hit and hit[3] or 0) or windower.ffxi.get_mob_by_target('me')
    DIED[id] = {t = now, index = m.index, u = w, el = el, to = killer and killer.index ~= m.index and killer.index or 0}
    if w.go == 'cut' and w.gone and (zan or M.set(o).statue ~= false) and X.still and X.still.statue then DIED[id].stands = select(2, pcall(X.still.statue, m, w.secs + 0.3)) == true end
    if (w.go == 'shake' or w.go == 'lines') and w.gone and M.set(o).seize ~= false and X.still and X.still.statue then DIED[id].stands = select(2, pcall(X.still.statue, m, w.secs + 0.3, 0.3)) == true end      -- (as bosses went: it begins to fall, and stops there)
    local set, v = M.look(o, key), many < 4 and loud(m)
    if v and set.snd ~= 'none' and not zan then SND.kill(set.snd, w.look or (M.death_of(set) or {})[1], el, set.pace, v, id, BLOW[el or -1] or 'light', set.sndl) end
    live[id] = {}                                        -- (whatever it had is over)
    begin(id, key, w, {shown = w.secs, el = el, u = w, rises = w.avatar ~= 'none', from = w.shape == 'toss' and killer and killer.x and way(m, killer) + 38 or nil})
end
function M.clear() if SND then SND.forget() end calm = os.clock() + 4; live, hits, dead = {}, {}, {}; BLINK = {}; LAST, DIED, FALLS, ZAN = {}, {}, {}, {} end
function M.packet(id, data)
    if id == 0x00A or id == 0x00B then return M.clear() end
    if id == 0x029 and data and #data >= 0x1A and M.o then
        local function n(at, k) local v = 0; for i = k, 1, -1 do v = v * 256 + data:byte(at + i) end return v end
        if DEADLY[n(0x18, 2) % 32768] then
            now = os.clock()
            local who = n(0x08, 4)
            local m = windower.ffxi.get_mob_by_id(who)
            if m and m.spawn_type == 16 then dies(who, m, I.O.is_ours(m, now), n(0x04, 4)) end
        end
    end
end
local MISS = {[15] = true, [16] = true, [17] = true, [18] = true, [29] = true, [63] = true, [75] = true, [84] = true, [106] = true, [188] = true, [282] = true, [283] = true, [324] = true, [354] = true}
local RESIST = {[85] = true, [284] = true, [653] = true, [654] = true, [655] = true, [656] = true}
local function hit_(id, act, a, friend, me)                   -- something landed. friend: on you or your party
    if not M.o or not (M.set(M.o).on or M.set(M.o).kills) then return end
    hush = not M.set(M.o).on and {true} or nil
    local o, cat, n, msg = M.o, act.category, act.param, a and a.message or 0
    now = os.clock()
    if n == 28787 then return end
    if msg == 31 then lost_one(id, tonumber(a.param)) end      -- (31: so many shadows took it and are gone)
    if cat == 4 and (n == 679 or n == 647 or n == 53) and not MISS[msg] and msg ~= 75 then blinks(o, id, n, act.actor_id) end
    local foe = D.is_enemy(act.actor_id)
    if DIED[id] then return end
    if (cat == 13 or cat == 11) and not foe and D.is_enemy(id) then local q = res.job_abilities[n]; if q and q.en == 'Zantetsuken' or cat == 11 and n == 2126 then ZAN[id] = now end end
    if not me and not friend and D.is_enemy(id) and not MISS[msg] and not RESIST[msg] and (cat <= 4 or cat == 6 or cat == 13 or cat == 14 or cat == 15) then      -- (what hit it last, for when it dies)
        local by = windower.ffxi.get_mob_by_id(act.actor_id)
        if G.pal(act.actor_id) or by and D.me_id == act.actor_id or by and (by.id or 0) > 0x01000000 and not foe then
            local q = cat == 4 and res.spells[n] or (cat == 13 or cat == 6 or cat == 14 or cat == 15) and res.job_abilities[n]
            local el = q and (q.element or 15) <= 7 and q.element or nil
            if a and (a.add_effect_param or 0) > 0 and CHAIN[a.add_effect_message or 0] then el = CHAIN[a.add_effect_message] end
            LAST[id] = {now, el, act.actor_id}
        end
    end
    local function one(key, more)
        local u = M.look(o, key)
        if not u.on or not ((me or friend) and ours(u, me) or not me and not friend and theirs(u, true)) then return false end
        if more.act and live[id] and live[id][key] and live[id][key].act == more.act then return true end
        live[id] = live[id] or {}
        live[id][key] = nil                              -- (again: from the start)
        more.shown = u.secs
        local s = begin(id, key, u, more)
        s.hit = now
        return true
    end
    if (cat == 6 or cat == 14 or cat == 15 or cat == 3) and not foe then
        -- on whoever it was for. At a monster: on whoever used it. (Weapon skills: always)
        if cat == 3 or not friend and not me then
            id = act.actor_id
            me = id == (windower.ffxi.get_player() or {}).id
            friend = me or G.pal(id)
        end
        if not me and not friend then return end
        local key = cat ~= 3 and BY_JA[n]
        local ja = key and res.job_abilities[n]
        local el = ja and (ja.element or 15) <= 7 and ja.element or nil
        if key and one(key, {el = el, act = act}) then return end
        if id == act.actor_id then one(cat == 3 and 'h_ws' or 'h_ja', {act = act}) end
        return
    end
    if cat == 4 then
        local sp = res.spells[n]
        if not sp or MISS[msg] and not RESIST[msg] then return end
        local el = (sp.element or 15) <= 7 and sp.element or nil
        if foe and friend then hits[id] = {now, act.actor_id, el} end
        if RESIST[msg] and foe then if one('h_resist', {el = el, by = act.actor_id}) then return end end
        local k = G.norm(sp.en)
        k = 'sp:' .. (G.moves[k] or k)
        local u = M.set(o).on and M.set(o).by[k]
        if u and u.on and M.spells()[k] then
            local lasts = u.when ~= 'once' and tonumber(sp.status) or nil
            if lasts and (lasts <= 0 or not friend and not me) then lasts = nil end
            if (me or friend) and ours(u, me) or not me and not friend and theirs(u, true) then
                if one(k, {el = el, by = act.actor_id, status = tonumber(sp.status), lasts = lasts}) then if lasts then live[id][k].shown = nil end return end
            end
        end
        if foe and friend then one('h_magic', {el = el, by = act.actor_id}) elseif friend and not foe and act.actor_id then one('h_ally', {el = el, by = act.actor_id}) end
    elseif cat == 11 or cat == 3 and foe then
        if not friend or not foe or MISS[msg] then return end
        hits[id] = {now, act.actor_id}
        if RESIST[msg] and one('h_resist', {by = act.actor_id}) then return end
        one('h_move', {by = act.actor_id})
    elseif cat == 1 or cat == 2 then
        if not friend or not foe or MISS[msg] or msg == 32 then return end      -- (32: dodged)
        hits[id] = {now, act.actor_id}
        if msg ~= 31 then one('h_melee', {by = act.actor_id}) end
    end
end

---- each frame
local function shown_k(u, s)                             -- how bright it is now
    local age = now - s.born
    local fresh, struck = math.max(0, math.min(1, (2.8 - age) / 0.8)), s.hit and math.max(0, math.min(1, (1.5 - (now - s.hit)) / 0.6)) or 0
    local left = s.ends and s.ends - now
    local last = left and left <= 10 and math.min(1, (10 - left) / 0.6) or 0
    if u.when == 'stay' or u.when == 'once' then return 1 end
    if u.when == 'faint' then return math.max(PIC[u.shape] and 0.7 or 0.34, fresh, struck, last) end
    if u.when == 'hit' then return math.max(fresh, struck) end
    return math.max(fresh, last)
end
local function show(m, s, u, nth, line, words)
    local age, h = now - s.born, s.key and hits[m.id]
    if h and h[1] ~= s.last_h and now - h[1] < 1 and h[1] >= s.born - 0.05 then s.last_h, s.hit = h[1], h[1]; s.hits = s.hits + 1; s.by = h[2]; if h[3] then s.hel = h[3] end end
    local by = s.by and windower.ffxi.get_mob_by_id(s.by)
    local a = {u = u, age = age, nth = nth, line = line, words = words, el = s.el or STATUS_EL[s.status or 0], status = s.status, from = s.from or way(m, by), ago = s.hit and now - s.hit or 10}
    if (u.shape == 'plates' or PIC[u.shape]) and s.n then a.plates = PIC[u.shape] and s.n or ({1, 2, 3, 4, 6, 6, 8})[math.min(7, s.n)] end
    if s.lost then a.lost = (now - s.lost) / 0.9 end
    local left = s.ends and s.ends - now
    if left then
        left = math.max(0, left)
        if s.long and s.long > 0 then a.part = left / s.long end
        if left <= 99 then a.num = math.max(1, math.ceil(left)) end
        if u.crack and s.long then a.crack = U.clamp(1 - left / math.min(s.long, 30) * 1.15, 0, 0.92) end
    end
    if u.crack then a.crack = math.max(a.crack or 0, math.min(0.85, s.hits * 0.14)) end
    if s.n then a.num = s.n end
    if s.shown and not s.out and age >= s.shown then s.out = now end
    if s.rises then s.rises = avatar(m, u, a.el, age, s.born * 7) end
    if s.out and not s.sang then s.sang = true; if s.key and s.key:sub(1, 2) ~= 'x_' then sing(m, u.snde) end end
    if s.out then
        local e = M.ENDS[END[u.ends]]
        local q = (now - s.out) / (u.shape == 'berg' and 1.5 or e[3])
        if q >= 1 or q < 0 then
            if s.rises then return true, {k = 0, ending = 1} end      -- (the avatar isn't done yet)
            return false
        end
        a.ending, a.up, a.k = END[u.ends], 1 - q, 1
        if u.crack or u.ends == 'shatter' then a.crack = math.max(a.crack or 0, 0.9) end
    else a.up, a.k = math.min(1.2, spring(age / 0.55)), shown_k(u, s) end
    if u.swait > 0 then                                  -- (only the avatar until then)
        if age < u.swait then return true, a end
        a.age = age - u.swait; if not a.ending then a.up = math.min(1.2, spring(a.age / 0.55)) end
    end
    body(m, u, a, s.born)
    if u.late and not a.ending then return true, a end   -- (only its ending: the pieces)
    local r, tall, col = draw(m, a)
    if r then tag(m, a, r, tall, col) end
    return true, a
end
local ORDER = {}
for i, q in ipairs(M.RULES) do ORDER[q[1]] = i end
local function all_of(m, o, S)                           -- everything one of them has: the newest few, the rest wait
    local l = {}
    for key, s in pairs(live[m.id] or {}) do l[#l + 1] = s; s.key = key end
    table.sort(l, function(a, b) if (a.shown ~= nil) ~= (b.shown ~= nil) then return a.shown ~= nil end if a.born ~= b.born then return a.born > b.born end return (ORDER[a.key] or 99) < (ORDER[b.key] or 99) end)
    local n, line = 0, 0
    for _, s in ipairs(l) do
        local u = s.u or M.look(o, s.key)
        local halo = u.shape == 'halo' or u.shape == 'crown' or FLOATS[u.shape] or s.key:sub(1, 2) == 'k_' or s.key:sub(1, 2) == 'x_'                   -- (over the head, in nobody's way: it doesn't count as one of them)
        if n < S.most or s.out or halo then
            if not M.look(o, s.key).on and not s.out then s.out = now end
            local alive, a = show(m, s, u, halo and 0 or n, line, S.words)
            if not alive then live[m.id][s.key] = nil
            else
                if a.k > 0.05 and not halo then n = n + 1 end
                if (u.icon and s.status or u.number and a.num) and not a.ending then line = line + 1 end
            end
        elseif s.shown and now - s.born > s.shown then live[m.id][s.key] = nil end
    end
    if live[m.id] and not next(live[m.id]) then live[m.id] = nil end
end
local KEYS = {'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}
-- everybody standing close to those whose shadows are pictures of them: they're to be kept out of those pictures
local crowd = 0
local function neighbours(me, page)
    if not X.dll.crowd or now < crowd and now > crowd - 1 then return end
    crowd = now + 0.2
    local of = page and {me} or {}
    if not page then
        local u = M.look(M.o, 'shadows')
        if u.on and PIC[u.shape] then of[1] = me end      -- (always known, so the first picture is a clean one too)
        for id, l in pairs(live) do for k in pairs(l) do if PIC[M.look(M.o, k).shape] then local m = id == me.id and me or windower.ffxi.get_mob_by_id(id); if m and m.x then of[#of + 1] = m end break end end end
        if EMO.now or X.keeping then of[#of + 1] = me end
    end
    local l, near = {}, {}
    if #of > 0 then
        if X.floor then X.floor() end                       -- (what they stand on)
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
            local kind = m.spawn_type
            if m.x and m.index and (m.valid_target or m.is_npc == false) and kind ~= 34 and (kind ~= 2 or (I.O.game_h(m.index) or 0) > 0.5) and not (kind == 16 and (m.hpp or 0) <= 0) then
                for _, w in ipairs(of) do
                    local dx, dy = m.x - w.x, m.y - w.y
                    if m.index ~= w.index and dx * dx + dy * dy < 64 then near[#near + 1] = {dx * dx + dy * dy, m.index, kind == 16 and U.clamp(G.radius(m) * 0.7, 0.4, 4) or 0.45}; break end
                end
            end
        end
    end
    table.sort(near, function(a, b) return a[1] < b[1] end)      -- (the closest two dozen)
    for i = 1, math.min(24, #near) do l[#l + 1] = near[i][2]; l[#l + 1] = near[i][3] end
    X.dll.crowd(unpack(l))
end
-- a picture of you kept for when others stand in the way: four seconds standing, and four fighting. Taken by itself, now and then, when nothing of you is up,
-- you stand still and nobody is in the way
local function own_file(name, k) return HERE .. 'data/emotes/' .. name .. '_self' .. k .. '.lem' end
function OWN.has(name, k)
    if OWN.who ~= name then OWN.who, OWN.got = name, {}; for i = 1, 2 do local f = io.open(own_file(name, i), 'rb'); if f then f:close(); OWN.got[i] = true end end end
    return OWN.got[k]
end
local function keep_own(me)
    if not X.dll.own or not X.dll.teach then return end
    local fights = me.status == 1
    OWN.has(me.name, 1)
    X.dll.own(me.index, OWN.got[1] and own_file(me.name, 1) or '', OWN.got[2] and own_file(me.name, 2) or '', fights and 1 or 0)
    local shown = false
    for k in pairs(live[me.id] or {}) do if PIC[M.look(M.o, k).shape] then shown = true end end
    local q = OWN.now
    if q then
        local s, stop = X.dll.teach(), EMO.now or me.status ~= q.status or math.abs(me.x - q.x) + math.abs(me.y - q.y) > 0.3 or now - q.t > 6 or now < q.t
        if s == 'done' or stop or s:match('^bad') or s == 'idle' then
            if s ~= 'done' and not EMO.now then X.dll.teach('stop') end
            OWN.now, X.keeping = nil, nil
            OWN.next = now + (s == 'done' and 5 or 1.5)
            if s == 'done' then OWN[q.k] = {q.look, now}; OWN.got[q.k] = true; if OWN.ask then OWN.say, OWN.ask = 'Got it', nil; I.snd(false) end
            elseif OWN.ask then OWN.say = s:match('^bad') and s:sub(5) or 'Stand still a moment' end
        elseif not shown then draw(me, {u = mend({shape = 'images'}, made('shadows')), k = 0.003, up = 1, age = 1, fight = false, teach = true, plates = 1}) end
        return
    end
    if OWN.ask and now > OWN.ask then OWN.ask = nil end
    if now < OWN.next and now > OWN.next - 10 then return end
    OWN.next = now + 0.4
    if EMO.now or not (me.status == 0 or fights) then return end
    local u = M.look(M.o, 'shadows')
    if not OWN.ask and (not u.on or not PIC[u.shape]) then return end
    local still = OWN.x == me.x and OWN.y == me.y
    OWN.x, OWN.y = me.x, me.y
    if not still then return end
    local look = tostring(I.O.dup_look(me.name)) .. ':' .. table.concat(me.models or {}, ',')
    local k = fights and 2 or 1
    if not OWN.ask and OWN[k] and (OWN[k][1] == look or now - OWN[k][2] < 180) then return end
    pcall(windower.create_dir, HERE .. 'data'); pcall(windower.create_dir, HERE .. 'data/emotes')
    X.keeping = true; OWN.now = {k = k, look = look, t = now, x = me.x, y = me.y, status = me.status}
    X.dll.teach(me.index, own_file(me.name, k), 30)
end
local tour
local function frame_(p, o, at, t, page)
    now, count, risen, M.o = at, 0, 0, o
    if calm == 0 then calm = at + 4 end                  -- (just loaded: what's on already doesn't call them)
    local S = M.set(o)
    str = 1
    local me = windower.ffxi.get_mob_by_index(p.index or 0)
    if not me or me.id ~= p.id then return end
    neighbours(me, page)
    EMO.look(me.name)
    if EMO.step(me) then return draw(me, {u = EMO.u or mend({shape = 'images'}, made('shadows')), k = 0.03, up = 1, age = 1, fight = false, teach = true, plates = 1}) end
    if page == 'tour' then keep_own(me); bodies = {}; tour(me, t, o); bodies_out(); return end
    if page then keep_own(me); bodies = {}; M.sample(me, t, o); bodies_out(); return end           -- (the page is open: the one you're looking at)
    if not S.on and not S.kills then if next(live) then M.clear() end return end
    hush = not (S.on and S.kills) and {not S.on, not S.kills} or nil
    keep_own(me)
    local who = {[p.id] = me}
    for _, k in ipairs(KEYS) do local q = (windower.ffxi.get_party() or {})[k]; local m = q and q.mob; if m and (m.index or 0) > 0 and (m.distance or 1e9) < 2500 and m.valid_target ~= false then who[m.id] = who[m.id] or m end end      -- (left behind when you're moved, they stay in Windower's list where they last were)
    local look = now >= (M.next or 0) or now < (M.next or 0) - 1
    if look then M.next = now + 0.2; for id, m in pairs(who) do rules_for(id, m, id == p.id, o) end end
    if t and not who[t.id] and (t.distance or 1e9) < 2500 and t.valid_target ~= false then
        if look then
            local any = false
            local every = ready(o)
            for _, q in ipairs(every) do local u = M.look(o, q[1]); if u.on and theirs(u, true) then any = true end end
            if any then
                for _, q in ipairs(every) do local u = M.look(o, q[1]); if q[4] and not theirs(u, true) and live[t.id] and live[t.id][q[1]] then live[t.id][q[1]] = nil end end
                M.only_all(t, o, true)
            end
        end
        who[t.id] = t
    end
    if look then                                         -- every other monster near that has something: the closest six
        local some, l = false, {}
        for _, q in ipairs(ready(o)) do local u = M.look(o, q[1]); if u.on and theirs(u) then some = true break end end
        local function one(id)
            if who[id] or l[id] then return end
            local m = windower.ffxi.get_mob_by_id(id)
            if m and m.spawn_type == 16 and (m.hpp or 0) > 0 and (m.distance or 1e9) < 1600 and m.valid_target ~= false then l[id] = true; l[#l + 1] = m end
        end
        if some then for id, b in pairs(D.mobs) do if next(b) then one(id) end end end
        for id in pairs(live) do if not DIED[id] then one(id) end end
        table.sort(l, function(a, b) return a.distance < b.distance end)
        for i, m in ipairs(l) do if i <= 6 or live[m.id] then M.only_all(m, o) end end
    end
    for id, m in pairs(who) do                           -- down, and up again
        if m.spawn_type ~= 16 then
            if m.status == 2 or m.status == 3 then dead[id] = now
            elseif dead[id] and (m.hpp or 0) > 0 then
                local u = M.look(o, 'h_raise')
                dead[id] = nil
                if u.on and ours(u, id == p.id) then live[id] = live[id] or {}; live[id].h_raise = nil; begin(id, 'h_raise', u, {shown = u.secs}) end
            end
        end
    end
    if look then                                         -- those who are down
        local down = {}
        for id, m in pairs(who) do if m.spawn_type ~= 16 and (m.status == 2 or m.status == 3) and (id == p.id or m.valid_target ~= false) and (id < 0x01000000 or m.spawn_type == 14) then local mine = id == p.id; down[id] = mine and 'k_me' or M.in_party(id) and 'k_party' or id < 0x01000000 and 'k_near' or nil end end
        for id, h in pairs(LAST) do                      -- (a monster that died without a word: of poison, or the word came late)
            local m = windower.ffxi.get_mob_by_id(id)
            if not m or now - h[1] > 300 or now < h[1] then LAST[id] = nil
            elseif (m.hpp or 0) <= 0 and (m.status == 2 or m.status == 3) then dies(id, m, true) end
        end
        if M.look(o, 'k_near').on then
            local l = {}
            for _, m in pairs(I.O.mob_array(now)) do
                if m.id and m.id < 0x01000000 and not who[m.id] and (m.status == 2 or m.status == 3) and (m.distance or 1e9) < 1600 and m.index and m.index > 0 then
                    local n = windower.ffxi.get_mob_by_id(m.id)      -- (the list can be a second old)
                    if n and n.valid_target ~= false and (n.status == 2 or n.status == 3) then l[#l + 1] = n end      -- (hidden or gone, they're still in Windower's list, as they were last)
                end
            end
            table.sort(l, function(a, b) return (a.distance or 0) < (b.distance or 0) end)
            for i = 1, math.min(6, #l) do down[l[i].id] = 'k_near' end
        end
        for id, key in pairs(down) do local u = M.look(o, key); if u.on then begin(id, key, u) end end
        for id, l in pairs(live) do for _, key in ipairs({'k_me', 'k_party', 'k_near'}) do if l[key] and down[id] ~= key and not l[key].out then l[key].out = now end end end
    end
    bodies = {}
    all_of(me, o, S)
    for id, m in pairs(who) do if id ~= p.id then all_of(m, o, S) end end
    for id in pairs(live) do                             -- others a spell landed on
        if not who[id] then
            local m = windower.ffxi.get_mob_by_id(id)
            if m and (m.distance or 1e9) < 2500 and (m.spawn_type ~= 16 or (m.hpp or 0) > 0 or DIED[id]) then if m.valid_target ~= false or DIED[id] then all_of(m, o, S) end else live[id] = nil end      -- (not there to be seen: kept, for when they're back)
        end
    end
    bodies_out()
    for id, f in pairs(FALLS) do
        local m = windower.ffxi.get_mob_by_id(id)
        if not m or now < f[1] or (m.hpp or 0) > 0 and now - f[1] > 3 then FALLS[id] = nil
        elseif m.status == 2 or m.status == 3 or now - f[1] > 2 then dies(id, m, true) end
    end
    M.ran = now
    if SND then SND.tick() end
    dozing(o)
    for id, d in pairs(DIED) do                          -- (gone, and it stays gone)
        local m = windower.ffxi.get_mob_by_id(id)
        if not m or m.index ~= d.index or now < d.t or now - d.t > 120 or (m.hpp or 0) > 0 and (d.zero or now - d.t > 1.5) then DIED[id], live[id] = nil, nil
        else
            if (m.hpp or 0) <= 0 then d.zero = true end
            if (m.distance or 1e9) < 2500 then melt(m, d.u, now - d.t, d.el, d.to) end
        end
    end
end
function M.frame(...) local ok, why = pcall(frame_, ...); hush = nil; if not ok then error(why, 0) end end
function M.hit(...) local ok, why = pcall(hit_, ...); hush = nil; if not ok then error(why, 0) end end
-- the game's own names over those whose body is gone: left out with it (overname.lua asks, each frame)
function M.gone_names()
    if not M.o or not next(DIED) or M.set(M.o).names == false or not M.ran or math.abs(os.clock() - M.ran) > 0.5 then return '' end
    local l = {}
    for id, d in pairs(DIED) do if d.u.gone and #l < 24 then l[#l + 1] = ('%d'):format(id) end end
    return table.concat(l, ' ')
end
function M.in_party(id) for _, k in ipairs(KEYS) do local q = (windower.ffxi.get_party() or {})[k]; if q and q.mob and q.mob.id == id then return true end end return false end
function M.only_all(t, o, target)                                -- your target: only the rules that are for it too
    if DIED[t.id] then return end
    local have = buffs_of(t, t.id, false)
    for _, q in ipairs(ready(o)) do
        local u = M.look(o, q[1])
        if not target and q[4] and not (u.on and theirs(u)) then local s = live[t.id] and live[t.id][q[1]]; if s and not s.out and not s.shown then s.out = now end
        elseif q[4] and u.on and theirs(u, target) then
            local st, e, n
            for _, s in ipairs(q[4]) do if have[s] then st, e = s, have[s]; if q[1] == 'shadows' then n = math.max(n or 0, shadows_of(t.id, s)) end end end
            local s = live[t.id] and live[t.id][q[1]]
            if st then
                s = begin(t.id, q[1], u, {status = st})
                if type(e) == 'number' then if not s.ends then s.long = e - now end s.ends = e end
                if n and s.n and n < s.n then s.lost = now end
                s.n = n
            elseif s and not s.out and not s.shown then s.out = now end
        end
    end
end
-- the settings are open: the one you've picked goes up on you, is hit, counts down and ends, over and over. Whatever setting is under the mouse shows what it does:
-- peek -> which part of the look, what it would be, and how that's shown ('swing': from little to much and back; 'keep': as it is, but it stays up while you change it)
M.about = {}
local SWING = {size = {60, 160}, tall = {60, 160}, power = {20, 100}, tile = {60, 260}, gap = {60, 180}, bpow = {10, 100}, asize = {60, 170}, adist = {60, 250}, dist = {60, 220}, lean = {0, 150}}
function M.peek()
    local W = I.W()
    local h = W and W.hover or ''
    if not W then return end
    if W.drop then                                       -- a list is open: the one in it under the mouse
        local d = W.drop
        local a = M.about[d.name]
        local v = a and d.list and d.list[tonumber(h:match('^drop_(%d+)$') or 0)]
        if v then return a[1], v[1] end
        return
    end
    local lk = h:match('^shd_fallen_(%l+)$')
    if lk then return 'whole', lk end
    for p, k in pairs({guard = 'guard', shape = 'shape', surf = 'surface', col = 'color', form = 'form', fight = 'fight', av = 'avatar', pose = 'pose', act = 'act', body = 'body', bcol = 'bcol', ptint = 'ptint'}) do local v = h:match('^shd_' .. p .. '_(%l+)$'); if v then return k, v end end
    local a = M.about[h] or M.about[(h:gsub('[+?-]$', ''))]
    if not a then return end
    local kind = a[2]
    if kind == 's' then return a[1], true end
    if kind == 'n' then return a[1], nil, h:match('?$') and 'swing' or 'keep' end
    if kind == 'd' then return a[1], a[3], a[1] ~= 'ends' and a[1] ~= 'when' and a[1] ~= 'who' and a[1] ~= 'most' and 'keep' or nil end
    return a[1], true
end
local HOLDS = {whole = true, guard = true, lean = true, up = true, side = true, size = true, tall = true, power = true, turn = true, tile = true, dist = true, gap = true, bpow = true, move = true, plates = true, icon = true, body = true, bcol = true, bare = true, ptint = true, crowd = true, calm_too = true, shape = true, surface = true, color = true}
local PLAYS = {}
local AVA = {avatar = true, pose = true, asize = true, adist = true, aside = true, asecs = true, flames = true}
local function others(who, me, t)                        -- who else would have it
    local l = {}
    if who == 'party' or who == 'all' or who == 'both' then for _, k in ipairs(KEYS) do local p = (windower.ffxi.get_party() or {})[k]; local m = p and p.mob; if m and m.id ~= me.id and (m.distance or 1e9) < 900 then l[#l + 1] = m end end end
    if who == 'all' and t and t.id ~= me.id then l[#l + 1] = t end
    if who == 'foes' or who == 'both' then
        local f = {}
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do if m.spawn_type == 16 and (m.hpp or 0) > 0 and m.valid_target ~= false and (m.distance or 1e9) < 1600 then f[#f + 1] = m end end
        table.sort(f, function(a, b) return a.distance < b.distance end)
        for i = 1, math.min(5, #f) do l[#l + 1] = f[i] end
    end
    return l
end
function tour(me, t, o)
    local S, l = M.set(o), {}
    if S.kills then for _, k in ipairs({'x_mob', 'x_nm', 'k_me'}) do if M.look(o, k).on then l[#l + 1] = k end end end
    if S.on then
        for _, q in ipairs(M.RULES) do if q[3] ~= 'die' and q[3] ~= 'ko' and #l < 40 and M.look(o, q[1]).on then l[#l + 1] = q[1] end end
        for k, u in pairs(S.by) do if k:sub(1, 3) == 'sp:' and u.on and #l < 40 then l[#l + 1] = k end end
    end
    local v = M.tour
    if #l == 0 then M.playing = nil; return end
    if not v or now < v.at or v.n ~= #l then v = {i = 1, at = now, n = #l}; M.tour = v end
    local k = l[v.i]
    local u = M.look(o, k)
    if now - v.at > (k:sub(1, 2) == 'x_' and U.clamp(u.secs + 1.4, 3.5, 7.5) or 3.2) then v.i, v.at = v.i % #l + 1, now; k = l[v.i] end
    if M.playing ~= M.name(k) then M.playing = M.name(k); local W = I.W(); if W then W.dirty = true end end
    local was = M.pick
    M.pick = k
    local ok, why = pcall(M.sample, me, t, o)
    M.pick = was
    if not ok then error(why, 0) end
end
function M.sample(me, t, o)
    local W = I.W()
    local hov = (W and W.hover or ''):match('^shd_rule_(.+)$')
    local key = hov or M.pick
    if not key then return end
    local s = M.s
    local u = M.look(o, key)
    local die = key:sub(1, 2) == 'x_'                    -- (how something dies: it plays from start to end. On the monster you target, or else on you)
    local HOLDS = die and PLAYS or HOLDS
    local mine = me
    if die and t and t.spawn_type == 16 and (t.hpp or 0) > 0 and t.index then me = t end
    if not s or s.key ~= key or now < s.born then s = {key = key, born = now, turn = 0}; M.s = s end
    local k, v, how = M.peek()
    local sign = k and k .. tostring(v) .. (how or '')
    if sign ~= s.peek then s.peek = sign; s.born = now - (AVA[k] and 0 or 0.4); s.turn = 0 end      -- (at once, without waiting for it to come round)
    local rule = RULE[key]
    if k == 'most' then                                  -- so many of them, one round the other
        local n = 0
        for _, q in ipairs(M.RULES) do
            local w = M.look(o, q[1])
            if n < math.min(v or 2, 12) and w.on and not FLOATS[w.shape] and not PIC[w.shape] and not w.bare and w.shape ~= 'halo' and w.shape ~= 'crown' then
                draw(me, {u = w, age = now - s.born, up = 1, k = 1, nth = n, el = n % 8, from = 0, ago = 10}); n = n + 1
            end
        end
        return
    end
    if k then
        local w = {}
        for a, b in pairs(u) do w[a] = b end
        if k == 'roll' then w = roll(u); if not s.rolled or now - s.rolled[1] > 1.6 or now < s.rolled[1] then s.rolled = {now, w} end w = s.rolled[2]
        elseif k == 'reset' then w = made(key)
        elseif k == 'whole' then w = dressed(key, v)
        elseif k == 'guard' or k == 'lean' and w.shape ~= 'guard' then w.shape = 'guard'; if k == 'guard' then w.guard = v end
        elseif k == 'ptint' and not tints(w.shape) then w.shape = 'chick'; w.ptint = v
        elseif k == 'shape' and LONE[v] then w.shape, w.plates = v, LONE[v]
        elseif how == 'swing' then
            local r = SWING[k]
            if r then w[k] = r[1] + (r[2] - r[1]) * (0.5 - 0.5 * math.cos((now - s.born) * 2.4)) elseif k == 'turn' then w.turn = math.floor((now - s.born) / 1.6) % 2 == 0 and 25 or 300 end
        elseif v ~= nil and k ~= 'random' then w[k] = v end      -- (one thing changed)
        if k == 'random' then if not s.rolled or now - s.rolled[1] > 1.6 or now < s.rolled[1] then s.rolled = {now, roll(u)} end w = s.rolled[2] end
        if k ~= 'random' then w.random = false end
        if die and FIXED[k] then w.way = 'set' end
        if k == 'shape' or k == 'surface' or k == 'move' or k == 'ends' or k == 'plates' or k == 'color' and not die then w.bare, w.late = false, false end
        if k == 'sink' then w.sink = true end
        if (k == 'bpow' or k == 'bcol' or k == 'bare') and w.body == 'none' then w.body = 'stone' end
        if (k == 'asize' or k == 'asecs' or k == 'flames' or k == 'pose' or k == 'adist' or k == 'aside') and w.avatar == 'none' then w.avatar = 'ifrit' end
        u = w
        if die and how == 'keep' then how = nil end
    end
    if die then                                          -- each time round another blow, or another surprise
        local e0 = M.ENDS[END[u.ends]][3]
        local long = math.max((u.mixin or 0) > 0 and 7.2 or 4.6, (u.way == 'set' and u.secs or 3) + e0 + 0.7, u.avatar ~= 'none' and (u.pose == 'kiss' or u.pose == 'snap') and 7.6 or 0)
        local n = math.floor((now - s.born) / long)
        local el = n % 9; if el == 8 then el = nil end
        local other = not k and M.mixed(u, s.born * 7 + n * 5)
        if u.way ~= 'set' or other then
            if not s.w or s.w[1] ~= n or s.w[2] ~= sign then
                local name = other or (u.way == 'blow' and (BLOW[el or -1] or 'light') or M.DEATHS[3 + math.floor(s.born * 7 + n * 5) % (#M.DEATHS - 2)][1])
                local w = dressed(key, 'x' .. name)
                w.up, w.side = u.up, u.side
                w.size, w.power, w.gone = U.clamp(w.size * u.size / 100, 50, 250), math.min(u.power, w.power), u.gone
                w.look = nil
                s.w = {n, sign, w, name}
            end
            u = s.w[3]
        elseif not u.random then s.w = nil
        else if not s.w or s.w[1] ~= n or s.w[2] ~= sign then s.w = {n, sign, roll(u)} end u = s.w[3] end
        u = paced(u, M.look(o, key))
        if SND and s.said and s.said ~= tostring(sign) then s.said = nil; SND.forget('page') end      -- (you've gone on to another)
        if M.hear and now - M.hear > 0.02 then           -- (heard when you click one: not as the mouse or the wheel goes by them)
            M.hear, s.born, s.said = nil, now, tostring(sign)
            local set, v = M.look(o, key), loud()
            if v then SND.forget('page'); if set.snd ~= 'none' then SND.kill(set.snd, s.w and s.w[4] or (M.death_of(set) or {})[1], el, set.pace, v, 'page', BLOW[el or -1] or 'light', set.sndl) end end
        end
        if SND then SND.tick() end
        local q, e = (now - s.born) % long, M.ENDS[END[u.ends]][3]
        if q > long - 0.35 then return end               -- (it's back for a moment, and dies again)
        local a = {u = u, age = q, el = el, from = me ~= mine and way(me, mine) + 38 or way(me) + 140, ago = 10, k = 1, part = 1 - math.min(1, q / u.secs), up = math.min(1.2, spring(q / 0.55))}
        if not u.bare then M.hold(me, u, high_of(me) or 2, key) end
        melt(me, u, q, el, me ~= mine and mine.index or 0)
        avatar(me, {avatar = u.avatar, asize = u.asize, asecs = math.min(u.asecs, long - 1.4), pose = u.pose, flames = u.flames, power = u.power, aside = u.aside, adist = u.adist}, el, q, n)
        if q > u.secs then
            local f = (q - u.secs) / e
            if f >= 1 then return end
            a.ending, a.up, a.crack = END[u.ends], 1 - f, (u.crack or u.ends == 'shatter') and 0.9 or 0
        end
        if u.swait > 0 then if q < u.swait then return end a.age = q - u.swait; if not a.ending then a.up = math.min(1.2, spring(a.age / 0.55)) end end
        body(me, u, a, 0)
        if not u.late or a.ending then draw(me, a) end
        return
    end
    local el0 = rule and STATUS_EL[(rule[4] or {})[1] or 0] or rule and rule[3] == 'ja' and rule[8] and rule[8].ja and (res.job_abilities[rule[8].ja] or {}).element or (M.spells()[key] or {}).el
    local av = u.avatar ~= 'none' and (M.tab == 'avatar' or AVA[k]) and rises(u, el0)
    local stay = k == 'secs' and math.min(8, u.secs) or av and math.min(15, math.max(u.asecs, select(2, pose_of(av, u, s.turn)))) + 0.6 or (k == 'sink' or k == 'crack') and 3.6 or 5
    local e = M.ENDS[END[(s.u and not k and s.u or u).ends]][3]
    local since = now - s.born
    local q = since % (stay + e + 0.7)
    if k == 'ends' or k == 'wave' then q = stay - 0.6 + since % (0.6 + e + 0.4) end      -- (an ending: only that, over and over)
    if k and (HOLDS[k] or how == 'keep' and not AVA[k] and k ~= 'secs' or k == 'random' or k == 'roll' or k == 'reset') or k == 'who' then q = math.min(since, 1.9) end      -- (it stays up)
    local turn = math.floor(since / (stay + e + 0.7))
    if turn ~= s.turn or not s.u and u.random then s.turn = turn; s.u = u.random and roll(u) or nil end
    if not u.random then s.u = nil end
    u = not k and s.u or u
    local el = el0 or math.floor(s.born * 7 + turn) % 6
    local a = {u = u, age = q, el = el, status = rule and (rule[4] and rule[4][1] or rule[5]) or nil, from = way(me, t), ago = q > 2 and q - 2 or 10, words = true, k = 1, part = 1 - q / stay, num = math.max(1, math.ceil(stay - q)), up = spring(q / 0.55)}
    a.up = math.min(1.2, a.up); a.fight = k == 'fight' or k ~= 'form' and (M.tab == 'act' or M.fighting) or false
    if HOLDS[k] or how == 'keep' or k == 'who' then a.age, a.part = since, 0.8 end
    if key ~= 'h_raise' or u.avatar ~= 'phoenix' then avatar(me, {avatar = u.avatar, asize = u.asize, asecs = av and u.asecs or math.min(u.asecs, stay - 0.4), pose = u.pose, flames = u.flames, power = u.power, aside = u.aside, adist = u.adist}, el, (HOLDS[k] and not AVA[k]) and 99 or q, s.turn) end
    if key == 'shadows' then local n = HOLDS[k] and 4 or math.max(1, 4 - math.floor(q / 1.25)); a.num = n; if u.shape == 'plates' or PIC[u.shape] then a.plates = n; if q > 1.25 and not HOLDS[k] then a.lost = q % 1.25 / 0.9 end end end
    if k == 'crowd' and PIC[u.shape] then a.plates, a.num = u.crowd, u.crowd end
    if u.crack and not HOLDS[k] then a.crack = math.min(0.92, q / stay) end
    if k == 'crack' then a.ago = q % 0.9 end             -- (hit again and again)
    if k == 'when' then                                  -- how that goes, in seven seconds: up, a hit, the last ones
        local z = since % 7
        local f = {born = now - z, hit = z > 3 and now - (z - 3) or nil, ends = u.when ~= 'once' and now + (6.4 - z) + (z < 4.6 and 20 or 0) or nil}
        a.age, a.ago, a.part, a.up, q = z, z > 3 and z - 3 or 10, 1 - z / 7, math.min(1.2, spring(z / 0.55)), z
        a.k = u.when == 'once' and (z < 3 and 1 or 0) or z < 6.4 and shown_k(u, f) or 0
        if a.k <= 0.02 then return end
        stay = 99
    end
    if q > stay then
        local f = (q - stay) / e
        if f >= 1 then return end
        a.ending, a.up, a.crack = END[u.ends], 1 - f, (u.crack or u.ends == 'shatter') and 0.9 or 0
    end
    if k == 'who' then
        local l = others(u.who, me, t)
        for _, m in ipairs(l) do body(m, u, a, 0); draw(m, a) end
        if u.who == 'foes' and #l > 0 then return end
    end
    body(me, u, a, 0)
    local r, tall, col = draw(me, a)
    if r then tag(me, a, r, tall, col); M.hold(me, u, tall, key) end
end
-- a ring in its middle: grab it there and put it where you want it (the mouse: M.mouse, asked by Libra's own). There while the mouse is near (2.0.8), with what it's for
function M.hold(m, u, tall, key)
    if not X.dll.spot then return end
    local mid = U.clamp(tall * 0.5, 0.35, 2.2)
    local x, y, big = (X.dll.spot(m.index, mid + (u.up or 0), u.side or 0) or ''):match('^(%S+) (%S+) (%S+)$')
    if not x then return end
    M.grip = {x = tonumber(x), y = tonumber(y), m = tonumber(big), t = now, key = key}
    if not (M.grab or M.near and not (I.W() or {}).hover) then return end      -- (nor while it's over the settings)
    X.dll.sign(m.index, PICS .. 'game/stunring.png', (M.grab or M.over) and 0.62 or 0.50, 0.02, u.side or 0, mid + (u.up or 0), (M.grab or M.over) and 1 or 0.55, 9, 0xFFFFFFFF, 1)
    if X.dll.words then
        local k = (M.grab or M.over) and 1 or 0.7
        for i, l in ipairs({'Drag To Move', 'Ctrl + Wheel: Size'}) do X.dll.words(m.index, FIELD .. 'letters.png', l, 0.15, 0.04, u.side or 0, math.max(0, mid + (u.up or 0) - 0.24 - 0.19 * i), k, 9, G.rgb({255, 225, 110}, 255), 0) end
    end
end
function M.mouse(t, x, y, delta, ctrl)
    local g = M.grip
    if not g or os.clock() - g.t > 0.25 or os.clock() < g.t - 1 or not M.o then
        M.over, M.near = false, false
        if M.grab then M.grab = nil; return true end
        return false
    end
    local ws = windower.get_windower_settings()
    local sx, sy = ws and ws.ui_x_res or 1920, ws and ws.ui_y_res or 1080
    local one = math.max(4, g.m * sy)                    -- (a metre there)
    if M.grab then
        if t == 0 then
            local fine = function(v) return math.floor(v * 20 + 0.5) / 20 end
            M.put(M.o, M.grab.key, 'side', U.clamp(fine(M.grab.side + (x - M.grab.x) / one), -6, 6)); M.put(M.o, M.grab.key, 'up', U.clamp(fine(M.grab.up - (y - M.grab.y) / one), -3, 8))
        elseif t == 2 then M.grab = nil; if I.save then I.save() end end
        return true
    end
    local dx, dy = x - g.x * sx, y - g.y * sy
    M.near = dx * dx + dy * dy < math.max(120, one * 1.3) ^ 2
    M.over = dx * dx + dy * dy < math.max(24, one * 0.34) ^ 2
    if not M.over then return false end
    if t == 1 then local u = M.look(M.o, g.key); M.grab = {x = x, y = y, up = u.up or 0, side = u.side or 0, key = g.key}; return true end
    if t == 10 and ctrl then local u = M.look(M.o, g.key); M.put(M.o, g.key, 'size', U.clamp(u.size + (delta > 0 and 5 or -5), 50, 250)); if I.save then I.save() end return true end
    return t == 2
end

---- its page
local GOLD = {230, 190, 90}
local GROUPS = {{'buff', 'Buffs', 'Spells that stay on you: Stoneskin, shadows, Aquaveil ...'}, {'en', 'Enfeebles', 'Sleep, Bind, Slow, Dia ... on you, your party and every monster near'}, {'ja', 'Abilities', 'Asylum, Sentinel, Invincible ...'}, {'sp', 'Two-Hour', 'Mighty Strikes, Chainspell, Azure Lore ...'}, {'hit', 'Reactions', 'For a moment, as something happens: a hit, a resist, being raised'}}
local EVERY = {{'every', 'All Buffs', 'Any buff, song, roll or ailment there is'}, {'jobs', 'By Job', 'Any ability of any job'}, {'spell', 'Any Spell', 'Give any spell or Blue Magic move a shield of its own'}}
local ENDS = {{'die', 'Kills', 'What a monster does as it dies: it burns away, shatters, turns to gold ...'}, {'ko', 'The Fallen', 'On you, your party or anyone near who\'s down'}}
local BUFFS = {{'set', 'With A Shield'}, {'magic', 'Magic'}, {'jobs', 'From Abilities'}, {'songs', 'Songs'}, {'rolls', 'Rolls'}, {'elem', 'Storms, Runes, Maneuvers'}, {'favor', 'Avatars\' Favor'}, {'geo', 'Geomancy'}, {'boost', 'Boosts'}, {'ail', 'Ailments'}, {'other', 'Food, Signet And More'}}
local JOBS = {{'set', 'With A Shield'}, {'WAR', 'Warrior'}, {'MNK', 'Monk'}, {'WHM', 'White Mage'}, {'BLM', 'Black Mage'}, {'RDM', 'Red Mage'}, {'THF', 'Thief'}, {'PLD', 'Paladin'}, {'DRK', 'Dark Knight'}, {'BST', 'Beastmaster'}, {'BRD', 'Bard'}, {'RNG', 'Ranger'}, {'SAM', 'Samurai'},
    {'NIN', 'Ninja'}, {'DRG', 'Dragoon'}, {'SMN', 'Summoner'}, {'BLU', 'Blue Mage'}, {'COR', 'Corsair'}, {'PUP', 'Puppetmaster'}, {'DNC', 'Dancer'}, {'SCH', 'Scholar'}, {'GEO', 'Geomancer'}, {'RUN', 'Rune Fencer'}}
M.epage = 'magic'
local SHORT = {carbuncle = 'Carby', orbs = 'Wisps', tonberry = 'Tonberry', reaper = 'Red Skull', butterfly = 'Souls'}
function M.death_of(u)                                   -- which of the ways to go this is; nil: one of your own
    for _, q in ipairs(M.DEATHS) do
        local on = true
        for k, v in pairs(q[4]) do if k ~= 'secs' and k ~= 'go' and k ~= 'gwait' and k ~= 'size' and k ~= 'glast' and k ~= 'power' and k ~= 'adist' and k ~= 'aside' and k ~= 'asize' and k ~= 'swait' and (u.way == 'set' or k == 'way') and u[k] ~= v then on = false end end
        if on and u.way == 'set' and ((q[4].body or 'none') ~= u.body or (q[4].bare or false) ~= u.bare or (q[4].go or 'melt') ~= u.go or (q[4].avatar or 'none') ~= u.avatar) then on = false end
        if on then return q end
    end
end
function M.death_pic(u) local q = M.death_of(u); return q and q[5] or u.shape end
local at_group = {shields = 'buff', kills = 'die'}
function M.page(p, A, y0, kills, H)
    H = H or 488
    local tab = kills and 'kills' or 'shields'
    if (M.group == 'die' or M.group == 'ko') ~= (kills or false) then M.group, M.pick = at_group[tab], nil end
    at_group[tab] = M.group
    local o = X.set()
    local S = M.set(o)
    local W = I.W()
    local L1, WD = A.L1, A.WD
    ---- left: which one
    A.card(p, L1, y0, WD, H, kills and 'Kills And The Fallen' or 'What Gets A Shield')
    local function turn(v) I.snd(false); M.group = v; M.pick = nil; A.changed() end
    A.choices(p, L1 + 10, y0 + 26, WD - 20, 'shd_group_', kills and ENDS or GROUPS, M.group, turn)
    if not kills then A.choices(p, L1 + 10, y0 + 49, WD - 20, 'shd_group_', EVERY, M.group, turn) end
    local list, spell, any = {}, M.group == 'spell', M.group == 'every' and 'epage' or M.group == 'jobs' and 'jpage' or nil
    local y = y0 + (kills and 56 or 77)
    if spell then
        local cats = {{'set', 'With A Shield'}}
        for _, c in ipairs(G.cats) do if c[1] ~= 'fav' and c[1] ~= 'skill' and c[1] ~= 'jobs' then cats[#cats + 1] = {c[1], c[2]} end end
        A.drop(p, L1 + 10, y, WD - 20, 'shd_cat', cats, M.spage, function(v) M.spage = v; A.changed() end, 'Which spells to choose from', 1)
        y = y + 26
        for k, q in pairs(M.spells()) do if M.spage == 'set' and S.by[k] or M.spage == q[3] then list[#list + 1] = {k, q[2], q} end end
        table.sort(list, function(a, b) return a[2] < b[2] end)
    elseif any then
        if not M.jpage then M.jpage = (windower.ffxi.get_player() or {}).main_job or 'WAR' end
        A.drop(p, L1 + 10, y, WD - 20, 'shd_cat', any == 'epage' and BUFFS or JOBS, M[any], function(v) M[any] = v; M.pick = nil; A.changed() end, any == 'epage' and 'Which buffs to choose from' or 'Whose abilities to choose from', 2)
        y = y + 26
        local from = any == 'epage' and M.EVERY or M.BY_JOB
        if M[any] == 'set' then
            local had = {}
            for _, l in pairs(from) do for _, q in ipairs(l) do if not had[q[1]] and M.look(o, q[1]).on then had[q[1]] = true; list[#list + 1] = {q[1], q[2], q} end end end
            table.sort(list, function(a, b) return a[2] < b[2] end)
        else for _, q in ipairs(from[M[any]] or {}) do list[#list + 1] = {q[1], q[2], q} end end
    else for _, q in ipairs(M.RULES) do if q[3] == M.group then list[#list + 1] = {q[1], q[2], q} end end end
    if not M.pick or spell ~= (M.pick:sub(1, 3) == 'sp:') or not RULE[M.pick] and not spell then M.pick = list[1] and list[1][1] or nil end
    local few = spell or any
    M.about = {}
    local cols, rows, w, h = 4, 5, 69, few and 62 or 66
    local each = cols * rows
    local pages = math.max(1, math.ceil(#list / each))
    local at = U.clamp(M.pages[M.group .. (spell and M.spage or any and M[any] or '')] or 1, 1, pages)
    for i = 1, each do
        local q = list[(at - 1) * each + i]
        if not q then break end
        local x, yy = L1 + 8 + (i - 1) % cols * (w + 1.5), y + math.floor((i - 1) / cols) * h
        local u, id, on = M.look(o, q[1]), 'shd_rule_' .. q[1], M.pick == q[1]
        local hot = p.hover == id
        local pic = spell and G.card(q[3][1]) or not spell and M.group == 'die' and PICS .. 'pick/' .. M.death_pic(u) .. '.png' or not spell and M.group == 'ko' and u.shape == 'guard' and PICS .. 'pick/a_' .. u.guard .. '.png' or not spell and M.group ~= 'hit' and q[3][5] and I.icon(q[3][5]) or not spell and PICS .. 'pick/' .. u.shape .. '.png' or nil
        p.icon(x + (w - 36) / 2, yy + 6, 36, pic, hot and p.hov or p.tile, false, {w, h - 4, on and GOLD or hot and p.bcol or p.edge, p.bg, x, yy})
        local f = #q[2] > 11 and 6.8 or 7.5
        p.lab(x + w / 2, yy + 50, A.cut(q[2], f, w - 3), f, u.on and {240, 240, 245} or p.soft, 'c')
        p.fill(x + w - 13, yy + 4, 9, 9, u.on and {70, 200, 95} or p.edge)
        p.hit(x, yy, w, h - 4, id, function() I.snd(false); M.pick = q[1]; A.changed() end, q[2] .. (u.on and ': On. ' or ': Off. ') .. (not spell and q[3][8] and q[3][8].tip and q[3][8].tip .. '. ' or '') .. 'Right-click: on or off')
        W.alts[id] = function() I.snd(u.on); M.pick = q[1]; M.put(o, q[1], 'on', not u.on); A.changed() end
    end
    if (M.group == 'ko' or M.group == 'die') and M.pick then                    -- whole looks, to begin from
        local yy, key, u = y + h + 6, M.pick, M.look(o, M.pick)
        p.lab(L1 + WD / 2, yy + 5, 'Pick A Look For: ' .. M.name(key), 9.5, {230, 190, 90}, 'c'); yy = yy + 16
        local die = M.group == 'die'
        local all, slot = die and M.DEATHS or M.FALLEN, 'look_' .. M.group
        local many = math.ceil(#all / 28)
        local on_page = U.clamp(M.pages[slot] or 1, 1, many)
        local function to(d) local n = U.clamp(on_page + d, 1, many); if n ~= on_page then M.pages[slot] = n; A.changed() end end
        W.wheel = to
        do                                               -- a bar down the side, as for the others: a click goes there, and so does the wheel
            local bx, bh = L1 + WD - 10, 4 * 54 - 3
            p.fill(bx, yy, 6, bh, p.edge)
            for i = 1, many do
                local id = 'shd_looks_' .. i
                if p.hover == id and i ~= on_page then p.fill(bx, yy + (i - 1) * bh / many, 6, bh / many, p.hov) end
                p.hit(bx - 2, yy + (i - 1) * bh / many, 11, bh / many, id, function() I.snd(false); M.pages[slot] = i; A.changed() end, 'Page ' .. i .. ' of ' .. many .. '. The mouse wheel does the same')
            end
            p.fill(bx, yy + (on_page - 1) * bh / many, 6, bh / many, GOLD)
        end
        for n = 1, 28 do
            local i = (on_page - 1) * 28 + n
            local q = all[i]
            if not q then break end
            local w1, h1 = 40.5, 52
            local xx, y2, id = L1 + 6 + (n - 1) % 7 * 41, yy + math.floor((n - 1) / 7) * 54, 'shd_fallen_' .. (die and 'x' or '') .. q[1]
            local on, hot = true, p.hover == id
            if die then on = M.death_of(u) == q else for k, v in pairs(q[4]) do if u[k] ~= v then on = false end end end
            local pic = die and q[5] or q[1] == 'reaper' and 'skullred' or q[4].guard and 'a_' .. q[4].guard or q[4].body and 'b_' .. q[4].body or q[4].shape
            p.icon(xx + 4.5, y2 + 3, 31, PICS .. 'pick/' .. pic .. '.png', hot and p.hov or p.tile, false, {w1 - 0.5, h1 - 3, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, y2})
            p.lab(xx + w1 / 2, y2 + 42, A.cut(die and q[6] or not die and (q[5] or SHORT[q[1]]) or q[2], 6.2, w1 - 1), 6.2, on and GOLD or {240, 240, 245}, 'c')
            p.hit(xx, y2, w1 - 0.5, h1 - 3, id, function() I.snd(false); local w = dressed(key, (die and 'x' or '') .. q[1]); w.on = true; w.up, w.side = u.up, u.side; if die then w.pace, w.start, w.size, w.gone, w.snd, w.mixin, w.also, w.sndl = u.pace, u.start, w.size, u.gone, u.snd, u.mixin, u.also, u.sndl; M.hear = os.clock() end S.by[key] = w; A.changed() end, q[2] .. ': ' .. q[3] .. (die and i > 2 and '. Right-click: ' .. (M.ticked(u.also, q[1]) and 'no longer one that turns up now and then' or 'one that turns up now and then') or ''))
            if die and i > 2 then
                if M.ticked(u.also, q[1]) then p.fill(xx + w1 - 11, y2 + 3, 7.5, 7.5, {70, 200, 95}) end
                W.alts[id] = function() I.snd(M.ticked(u.also, q[1])); M.put(o, key, 'also', M.tick_it(u.also, q[1])); if u.mixin == 0 and M.look(o, key).also ~= '' then M.put(o, key, 'mixin', 25) end A.changed() end
            end
        end
        yy = yy + 4 * 54 + 1
        if die then
            A.line(p, L1, yy, WD, {'d', 'Now And Then Another', {{0, 'Never'}, {10, '1 In 10'}, {25, '1 In 4'}, {50, 'Every Other'}, {75, '3 In 4'}}, u.mixin, function(v) M.put(o, key, 'mixin', v) end, 'Right-click the ones that may turn up (green). None ticked: any of them. The rest goes as you picked'}, 'Fallen4')
            yy = yy + 23
            A.line(p, L1, yy, WD, {'b', 'The Same For Both', 'Do That', function() local other = key == 'x_mob' and 'x_nm' or 'x_mob'; local w, was = {}, M.look(o, other).on; for a, b in pairs(M.look(o, key)) do w[a] = b end; w.on = was; S.by[other] = w; A.changed() end, 'Monsters and notorious ones get this look'}, 'Fallen2')
            A.line(p, L1, yy + 23, WD, {'s', S, 'allkills', 'Others\' Kills Too', 'Off: only monsters you, your party or alliance were fighting'}, 'Fallen3')
        else A.line(p, L1, yy, WD, {'b', 'The Same For All Three', 'Do That', function() for _, k in ipairs({'k_me', 'k_party', 'k_near'}) do if k ~= key then local w, was = {}, M.look(o, k).on; for a, b in pairs(M.look(o, key)) do w[a] = b end; w.on = was; w.who = made(k).who; S.by[k] = w end end A.changed() end, 'You, your party and others get this look'}, 'Fallen1') end
    end
    if #list == 0 then p.lab(L1 + WD / 2, y + 60, any and 'None yet. Choose from the list above, then turn one on' or 'None yet. Choose a kind of spell above, then turn one on', 8.5, p.soft, 'c') end
    if pages > 1 then                                    -- a bar down the side: which of them you're on. A click on it goes there, and so does the wheel
        local slot = M.group .. (spell and M.spage or any and M[any] or '')
        local bx, by, bh = L1 + WD - 11, y, rows * h - 5
        local each_h = bh / pages
        p.fill(bx, by, 6, bh, p.edge)
        for i = 1, pages do
            local id = 'shd_scroll_' .. i
            if p.hover == id and i ~= at then p.fill(bx, by + (i - 1) * each_h, 6, each_h, p.hov) end
            p.hit(bx - 3, by + (i - 1) * each_h, 12, each_h, id, function() I.snd(false); M.pages[slot] = i; A.changed() end, 'Page ' .. i .. ' of ' .. pages .. '. The mouse wheel does the same')
        end
        p.fill(bx, by + (at - 1) * each_h, 6, each_h, GOLD)
    end
    if pages > 1 then A.pager(p, L1 + 8, y + rows * h + 1, WD - 16, 'shd_page', at, pages, function(n) M.pages[M.group .. (spell and M.spage or any and M[any] or '')] = n end) end
    local by = y0 + H - 23 * 2 - 6
    if kills then A.line(p, L1, by + 23, WD, {'s', S, 'kills', 'Kills And The Fallen', 'All of them, on or off. The shields have a switch of their own'}, 'Shields1')
    else
        A.line(p, L1, by, WD, {'s', S, 'on', 'Shields', 'All of them, on or off. Kills and the fallen have a switch of their own'}, 'Shields1')
        A.line(p, L1, by + 23, WD, {'d', 'Most On One Person', {{1, 'One'}, {2, 'Two'}, {3, 'Three'}, {4, 'Four'}, {6, 'Six'}, {8, 'Eight'}, {12, 'All Of Them'}}, S.most, function(v) S.most = v end, 'When somebody has several at once: the newest ones show, one round the other. Floating things, halos and crowns don\'t count'}, 'Shields2')
    end
    M.about.Shields2 = {'most', 'd', S.most}
    ---- right: how it looks and when it shows
    local key = M.pick
    -- one line of it, and what the mouse over it is to show
    local NUM = {['How Far Out'] = 'gap', ['How Strong'] = 'bpow', Size = 'size', Height = 'tall', Brightness = 'power', ['Turning Speed'] = 'turn', ['Pattern Size'] = 'tile', ['How Big'] = 'asize', ['How Far Away'] = 'adist', ['Where It Stands'] = 'aside', Distance = 'dist', ['How Far It Leans'] = 'lean', ['It Starts After'] = 'gwait', ['How It Goes'] = 'go', ['Higher Or Lower'] = 'up', ['To The Side'] = 'side', Seconds = M.tab == 'avatar' and 'asecs' or 'secs',
        ['How It Moves'] = 'move', ['How It Ends'] = 'ends', ['Who Gets It'] = 'who', ['When It Shows'] = 'when', ['Most At Once'] = 'crowd', ['Roll A Look'] = 'roll', ['As It Came'] = 'reset'}
    local function line(yy, q, id)
        A.line(p, A.L2, yy, WD, q, id)
        if q[1] == 's' then if q[3] ~= 'on' and q[3] ~= 'names' and q[3] ~= 'still' and q[3] ~= 'slump' and q[3] ~= 'xiris' and q[3] ~= 'statue' and q[3] ~= 'seize' and q[3] ~= 'odin' and q[3] ~= 'sounds' then M.about[id] = {q[3], 's'} end return end
        local k = NUM[q[2]] or q[1] == 'd' and q[2]:match('^How Many') and 'plates'
        if not k then return end
        M.about[id] = {k, q[1], q[4]}
        p.hit(A.L2 + 4, yy, WD - 170, 21, id .. '?', nil, q[6] or 'Hold the mouse here to see what it does')
        if p.hover == id .. '?' then p.lab(A.L2 + 12, yy + 10, q[2], 9, {240, 240, 245}) end
    end
    local x = A.L2
    A.card(p, x, y0, WD, H, key and (M.group == 'die' and 'How They Die: ' or M.group == 'ko' and 'When Down: ' or '') .. M.name(key) or 'Its Look')
    if not key then return end
    local u = M.look(o, key)
    local tabs = {{'look', 'Look', 'Its shape, what it\'s made of, its color, how it moves and ends'}, {'model', 'Model', 'On the body itself: stone, ice, fire, gold ...'}, {'size', 'Size', 'How big, how bright, how fast'}, {'avatar', 'Avatar', 'One of the avatars rises beyond them as it goes up'}, {'when', 'When', 'Who gets it, when it shows, the countdown'}}
    if SND then tabs[#tabs + 1] = {'sound', 'Sound', 'What it sounds like'} end
    if u.shape == 'images' or u.shape == 'sils' then table.insert(tabs, 4, {'act', 'Acts', 'What they do by themselves: jump, dance, emotes'}) elseif M.tab == 'act' then M.tab = 'look' end
    A.choices(p, x + 10, y0 + 26, WD - 20, 'shd_tab_', tabs, M.tab, function(v) I.snd(false); M.tab = v; A.changed() end)
    local px = setmetatable({}, {__index = function(_, k) return u[k] end, __newindex = function(_, k, v) M.put(o, key, k, v) end})
    local function num(k, d, lo, hi) return function() M.put(o, key, k, U.clamp(I.step(u[k], d), lo, hi)) end end
    local yy = y0 + 51
    line(yy, {'s', px, 'on', kills and 'This One Is On' or 'This Shield Is On', 'Right-clicking its picture does the same'}, 'This Shield0'); yy = yy + 25
    if M.tab == 'look' then
        local function set(k, v) return function() I.snd(false); M.put(o, key, k, v); A.changed() end end
        if M.kind_of ~= key .. u.shape then M.kind_of, M.kind = key .. u.shape, KIND[u.shape][1] end      -- (the kind it is, until another's asked for)
        p.lab(x + 12, yy + 7, 'Shape: ' .. M.SHAPES[SHAPE[u.shape]][2], 8.5, p.soft); yy = yy + 18
        A.choices(p, x + 10, yy - 2, WD - 20, 'shd_kind_', M.KINDS, M.kind, function(v) I.snd(false); M.kind = v; A.changed() end); yy = yy + 23
        local these = M.KINDS[({show = 2, float = 3, pet = 4, fallen = 5})[M.kind] or 1][4]
        for i, k in ipairs(these) do
            local q = M.SHAPES[SHAPE[k]]
            local each = #these > 20 and 13 or 10
            local step, wide = 286 / each, #these > 20 and 20.8 or 27
            local xx, yy, id, on = x + 10 + (i - 1) % each * step, yy + math.floor((i - 1) / each) * 33, 'shd_shape_' .. q[1], u.shape == q[1]
            p.icon(xx + 1, yy + (30 - wide + 3) / 2, wide - 3, PICS .. 'pick/' .. q[1] .. '.png', p.tile, false, {wide, 30, on and GOLD or p.hover == id and p.bcol or p.edge, p.bg, xx, yy})
            p.hit(xx, yy, wide, 30, id, function() I.snd(false); M.put(o, key, 'shape', q[1]); if LONE[q[1]] then M.put(o, key, 'plates', LONE[q[1]]) end A.changed() end, q[2] .. ': ' .. q[3])
        end
        yy = yy + 74
        if u.shape == 'guard' then
            yy = yy - 34
            p.lab(x + 12, yy + 7, 'Who: ' .. M.AVATARS[AVATAR[u.guard]][2], 8.5, p.soft); yy = yy + 16
            for i, q in ipairs(M.AVATARS) do
                local xx, y2, id, on = x + 9 + (i - 1) % 9 * 32, yy + math.floor((i - 1) / 9) * 44, 'shd_guard_' .. q[1], u.guard == q[1]
                local hot = p.hover == id
                p.icon(xx + 1.5, y2 + 2, 28, PICS .. 'pick/a_' .. q[1] .. '.png', hot and p.hov or p.tile, false, {31, 42, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, y2})
                p.lab(xx + 15.5, y2 + 36, A.cut(q[2], 5.6, 31), 5.6, on and GOLD or {240, 240, 245}, 'c')
                p.hit(xx, y2, 31, 42, id, set('guard', q[1]), q[2])
            end
            yy = yy + 89 - 108
        elseif FLOATS[u.shape] then p.lab(x + 12, yy + 7, (u.shape == 'berg' or u.shape == 'torn2' or u.shape == 'murk' or u.shape == 'hold' or u.shape == 'circle' or u.shape == 'numb' or u.shape == 'needle' or u.shape == 'pull') and 'As big, and as fast, as you like: under Size' or 'How many, and how fast: under Size', 8.5, p.soft); yy = yy - 90
        elseif PIC[u.shape] then                             -- (what they're made of is themselves: how they stand instead)
            if u.shape == 'aura' then p.lab(x + 12, yy + 7, 'It stays close round them, one band for each shadow', 8.5, p.soft); yy = yy + 16
            else
                for n, w in ipairs({{'form', 'They Stand: '}, {'fight', 'In Combat: '}}) do
                    local y1 = yy + (n - 1) * 50
                    p.lab(x + 12, y1 + 7, w[2] .. M.FORMS[FORM[u[w[1]]]][2], 8.5, p.soft)
                    for i, q in ipairs(M.FORMS) do
                        local xx, id, on = x + 10 + (i - 1) * 35.6, 'shd_' .. w[1] .. '_' .. q[1], u[w[1]] == q[1]
                        p.icon(xx + 1.5, y1 + 17.5, 27, PICS .. 'pick/f_' .. q[1] .. '.png', p.tile, false, {30, 30, on and GOLD or p.hover == id and p.bcol or p.edge, p.bg, xx, y1 + 16})
                        p.hit(xx, y1 + 16, 30, 30, id, function() I.snd(false); M.fighting = w[1] == 'fight'; M.put(o, key, w[1], q[1]); A.changed() end, q[2] .. ': ' .. q[3])
                    end
                end
                line(yy + 102, {'n', 'How Far Out', u.gap .. '%', num('gap', -10, 50, 200), num('gap', 10, 50, 200)}, 'This Shield60'); yy = yy + 16
            end
        else
            p.lab(x + 12, yy + 7, 'Made Of: ' .. M.SURFACES[SURF[u.surface]][2], 8.5, p.soft); yy = yy + 16
            for i, q in ipairs(M.SURFACES) do
                local xx, y2, id, on = x + 10 + (i - 1) % 8 * 35.6, yy + math.floor((i - 1) / 8) * 37, 'shd_surf_' .. q[1], u.surface == q[1]
                p.icon(xx + 2, y2 + 2, 30, PICS .. 'pick/s_' .. q[1] .. '.png', p.tile, false, {34, 34, on and GOLD or p.hover == id and p.bcol or p.edge, p.bg, xx, y2})
                p.hit(xx, y2, 34, 34, id, set('surface', q[1]), q[2])
            end
        end
        yy = yy + 114
        p.lab(x + 12, yy + 7, u.shape == 'guard' and 'It has its own colors' or (u.shape == 'skull' or u.shape == 'butterfly') and 'Its Fire: ' .. M.COLORS[COL[u.color]][2] or tints(u.shape) and 'Their Color: ' .. (u.ptint == 'own' and 'Their Own' or u.ptint == 'elem' and 'By Element' or M.COLORS[COL[u.ptint]][2]) or 'Color: ' .. M.COLORS[COL[u.color]][2], 8.5, p.soft); yy = yy + 16
        local pets = tints(u.shape)
        local field, sw = pets and 'ptint' or 'color', u.shape == 'guard' and {} or M.COLORS
        if pets then sw = {{'own', 'Their Own', {170, 150, 120}, {110, 95, 80}}}; for _, q in ipairs(M.COLORS) do sw[#sw + 1] = q end end
        local each = 285 / math.max(17, #sw)
        for i, q in ipairs(sw) do
            local xx, id, on = x + 10 + (i - 1) * each, (pets and 'shd_ptint_' or 'shd_col_') .. q[1], u[field] == q[1]
            p.fill(xx, yy, each - 1.25, 20, on and {255, 255, 255} or p.hover == id and GOLD or p.edge)
            local n = q[1] == 'elem' and 3 or #q - 2
            for j = 1, n do p.fill(xx + 2, yy + 2 + (j - 1) * 16 / n, each - 5.25, 16 / n, q[1] == 'elem' and ELEMENT[({0, 4, 5})[j]] or q[2 + j]) end
            p.hit(xx, yy, each - 0.75, 20, id, set(field, q[1]), q[1] == 'elem' and 'The color of the spell\'s own element' or q[1] == 'own' and 'As they are in the game' or pets and n > 1 and q[2] .. ': each of them another of these' or q[2])
        end
        yy = yy + (u.shape == 'guard' and 4 or 25)
        local solid = not FLOATS[u.shape] and not PIC[u.shape] and u.shape ~= 'guard'      -- (what's made of something: only then it can flow, crack or empty)
        local lines = {
            solid and {'d', 'How It Moves', M.MOVES, u.move, function(v) M.put(o, key, 'move', v) end} or false,
            {'d', 'How It Ends', M.ENDS, u.ends, function(v) M.put(o, key, 'ends', v) end, 'When the buff wears off, or its time is up'},
            {'s', px, 'random', 'A New Look Each Time', 'Shape, surface, color and ending are picked for you, another each time it comes up'},
            u.ends == 'shatter' and solid and {'s', px, 'wave', 'Shock Wave', 'A ring of light runs out over the ground as it breaks'} or false,
        }
        for i, q in ipairs(lines) do if q then line(yy, q, 'This Shield' .. i); yy = yy + 23 end end
    elseif M.tab == 'model' then
        p.lab(x + 12, yy + 7, 'On The Body: ' .. (u.body == 'elem' and 'By Its Element' or M.BODIES[BODY[u.body]][2]), 8.5, p.soft); yy = yy + 16
        for i, q in ipairs(M.BODIES) do
            local xx, y2, id, on = x + 9 + (i - 1) % 7 * 41, yy + math.floor((i - 1) / 7) * 50, 'shd_body_' .. q[1], u.body == q[1]
            local hot = p.hover == id
            p.icon(xx + 3, y2 + 2, 34, PICS .. 'pick/b_' .. q[1] .. '.png', hot and p.hov or p.tile, false, {40, 47, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, y2})
            p.lab(xx + 20, y2 + 41, A.cut(q[2], 6.2, 40), 6.2, on and GOLD or {240, 240, 245}, 'c')
            p.hit(xx, y2, 40, 47, id, function() I.snd(q[1] == 'none'); M.put(o, key, 'body', q[1]); A.changed() end, q[2] .. ': ' .. q[3])
        end
        yy = yy + 5 * 50 + 2
        p.lab(x + 12, yy + 7, 'Color: ' .. (u.bcol == 'own' and 'Its Own' or M.COLORS[COL[u.bcol]][2]), 8.5, p.soft); yy = yy + 16
        local swatch = {{'own', 'Its Own', {150, 150, 160}, {90, 90, 100}}}
        for _, q in ipairs(M.COLORS) do swatch[#swatch + 1] = q end
        for i, q in ipairs(swatch) do
            local xx, id, on = x + 10 + (i - 1) * 285 / #swatch, 'shd_bcol_' .. q[1], u.bcol == q[1]
            p.fill(xx, yy, 14.5, 20, on and {255, 255, 255} or p.hover == id and GOLD or p.edge)
            local n = q[1] == 'elem' and 3 or #q - 2
            for j = 1, n do p.fill(xx + 2, yy + 2 + (j - 1) * 16 / n, 10.5, 16 / n, q[1] == 'elem' and ELEMENT[({0, 4, 5})[j]] or q[2 + j]) end
            p.hit(xx, yy, 15, 20, id, function() I.snd(false); M.put(o, key, 'bcol', q[1]); A.changed() end, q[1] == 'own' and 'Stone is grey, fire is orange, gold is gold ...' or q[1] == 'elem' and 'The color of the spell\'s own element' or q[2])
        end
        yy = yy + 27
        line(yy, {'n', 'How Strong', u.bpow .. '%', num('bpow', -10, 10, 100), num('bpow', 10, 10, 100), 'Less: their own colors still show through'}, 'This Shield80'); yy = yy + 23
        line(yy, {'s', px, 'bare', 'Only The Model', 'No shield or anything else round them, only what\'s on the body'}, 'This Shield81'); yy = yy + 23
        if key:sub(1, 2) == 'x_' then line(yy, {'s', px, 'gone', 'The Body Goes', 'How: under When. Its sparks have the color under Look'}, 'This Shield83'); yy = yy + 23 end
        if key == 'spikes' or key == 'barspell' then line(yy, {'b', 'By Its Element', u.body == 'elem' and 'It Is' or 'Do That', function() M.put(o, key, 'body', 'elem'); A.changed() end, 'Fire for Blaze Spikes, ice for Ice Spikes ...'}, 'This Shield82'); yy = yy + 23 end
        if X.xiris and X.xiris.here() then line(yy, {'s', S, 'xiris', 'Works With XIris', 'XIris lets the game draw whoever this is on, for as long as it lasts: they have the game\'s plain light until then. For all of these, deaths and dozing too'}, 'This Shield84')
        else p.lab(x + 12, yy + 10, 'It fits them exactly: the game\'s own model, drawn again', 8, p.soft) end
        if X.dll and X.dll.skin and X.dll.skin() == 'no' then p.lab(x + 12, yy + 24, 'Your graphics card can\'t do these', 8.5, GOLD) end
    elseif M.tab == 'act' then
        p.lab(x + 12, yy + 7, 'What They Do: ' .. M.ACTS[ACT[u.act]][2], 8.5, p.soft); yy = yy + 16
        for i, q in ipairs(M.ACTS) do
            local xx, id, on = x + 9 + (i - 1) * 57.4, 'shd_act_' .. q[1], u.act == q[1]
            local hot = p.hover == id
            p.icon(xx + 5, yy + 4, 45, PICS .. 'pick/t_' .. q[1] .. '.png', hot and p.hov or p.tile, false, {55, 67, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, yy})
            p.lab(xx + 27, yy + 58, A.cut(q[2], 7, 53), 7, on and GOLD or {240, 240, 245}, 'c')
            p.hit(xx, yy, 55, 67, id, function() I.snd(false); M.put(o, key, 'act', q[1]); A.changed() end, q[3])
        end
        yy = yy + 74
        line(yy, {'s', px, 'calm_too', 'Out Of Combat Too', 'Off: they mimic you until a fight starts'}, 'This Shield70'); yy = yy + 23
        line(yy, {'b', 'Your Picture', OWN.ask and 'Taking It ...' or OWN.has((windower.ffxi.get_player() or {}).name, 1) and 'Take A New One' or 'Take It Now', function() OWN.ask, OWN.next, OWN.say = os.clock() + 20, 0, 'Stand still, away from the others'; A.changed() end, 'What they show while others stand in you or in front of you'}, 'This Shield71'); yy = yy + 30
        p.lab(x + 12, yy + 7, 'Teach Them An Emote', 9.5, GOLD); yy = yy + 18
        local me = windower.ffxi.get_player() or {}
        EMO.look(me.name)
        for i, q in ipairs(M.EMOTES) do
            local w, xx, y2, id, has = 92, x + 10 + (i - 1) % 3 * 95.5, yy + math.floor((i - 1) / 3) * 27, 'shd_emo_' .. q[1], EMO.have[q[1]]
            local hot, busy = p.hover == id, EMO.now == q
            p.fill(xx, y2, w, 23, busy and GOLD or hot and p.bcol or p.edge); p.fill(xx + 1, y2 + 1, w - 2, 21, hot and p.hov or p.tile)
            p.lab(xx + w / 2, y2 + 11.5, q[2], 8, has and {240, 240, 245} or p.soft, 'c')
            p.fill(xx + w - 12, y2 + 4, 8, 8, busy and {235, 80, 70} or has and {70, 200, 95} or p.edge)
            p.hit(xx, y2, w, 23, id, function() I.snd(false); EMO.teach(me, q); A.changed() end, has and 'They know it. Click: teach it again. Right-click: forget it' or 'You do /' .. q[1] .. ', and they learn it as you look then')
            if has then W.alts[id] = function() I.snd(true); os.remove(emote_file(q[1])); EMO.have[q[1]], EMO.sent = nil, ''; EMO.deal(); EMO.say = 'They forgot ' .. q[2]; A.changed() end end
        end
        yy = yy + 4 * 27 + 8
        p.lab(x + WD / 2, yy + 6, OWN.say or EMO.say or 'Click one: you do it, and they learn it', 9, EMO.now and GOLD or {240, 240, 245}, 'c')
        p.lab(x + WD / 2, yy + 24, 'Turn the camera first: they show the side you see now', 8, p.soft, 'c')
        p.lab(x + WD / 2, yy + 38, 'Come close, stand still, four seconds each', 8, p.soft, 'c')
        p.lab(x + WD / 2, yy + 52, 'They keep the gear you wore', 8, p.soft, 'c')
    elseif M.tab == 'avatar' then
        local l = {{'none', 'None', 'Only the shield'}, {'elem', 'Element', 'Whichever goes with its element: Ifrit for fire, Shiva for ice ...'}}
        for _, q in ipairs(M.AVATARS) do l[#l + 1] = {q[1], q[2], q[2] .. ' rises beyond them'} end
        p.lab(x + 12, yy + 7, 'Rises With It: ' .. (u.avatar == 'none' and 'None' or u.avatar == 'elem' and 'By Element' or M.AVATARS[AVATAR[u.avatar]][2]), 8.5, p.soft); yy = yy + 16
        for i, q in ipairs(l) do
            local xx, y2, id, on = x + 9 + (i - 1) % 7 * 41, yy + math.floor((i - 1) / 7) * 58, 'shd_av_' .. q[1], u.avatar == q[1]
            local hot = p.hover == id
            p.icon(xx + 2, y2 + 3, 36, q[1] == 'elem' and HERE .. 'img/elements/0.png' or q[1] ~= 'none' and PICS .. 'pick/a_' .. q[1] .. '.png' or nil, hot and p.hov or p.tile, false, {40, 55, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, y2})
            if q[1] == 'none' then p.lab(xx + 20, y2 + 22, 'x', 14, p.soft, 'c') end
            p.lab(xx + 20, y2 + 48, A.cut(q[2], 6.2, 39), 6.2, on and GOLD or {240, 240, 245}, 'c')
            p.hit(xx, y2, 40, 55, id, function() I.snd(q[1] == 'none'); M.put(o, key, 'avatar', q[1]); A.changed() end, q[3])
        end
        yy = yy + 3 * 58 + 2
        if u.avatar ~= 'none' then
            local who = (rises(u, 0) or {})[1] or 'ifrit'
            p.lab(x + 12, yy + 7, 'What It Does: ' .. M.POSES[POSE[u.pose]][2], 8.5, p.soft); yy = yy + 16
            local poses = {}
            for _, q in ipairs(M.POSES) do if q[1] ~= 'snap' or who == 'shiva' then poses[#poses + 1] = q end end
            local pw = #poses > 8 and 32 or 36      -- (their width)
            for i, q in ipairs(poses) do
                local xx, id, on, ok = x + 9 + (i - 1) * pw, 'shd_pose_' .. q[1], u.pose == q[1], can(who, q[1])
                local hot = p.hover == id
                p.icon(xx + 1, yy + 3, pw - 3, ok and q[1] ~= 'any' and PICS .. 'pick/m_' .. who .. '_' .. q[1] .. '.png' or nil, hot and p.hov or p.tile, false, {pw - 1, 50, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, yy})
                if q[1] == 'any' or not ok then p.lab(xx + pw / 2 - 0.5, yy + 20, q[1] == 'any' and ok and '?' or '-', 15, on and GOLD or p.soft, 'c') end
                p.lab(xx + pw / 2 - 0.5, yy + 44, A.cut(q[1] == 'kiss' and 'Famous' or q[1] == 'snap' and 'Snap' or q[2], 6.2, pw - 1), 6.2, on and GOLD or ok and {240, 240, 245} or p.soft, 'c')
                p.hit(xx, yy, pw - 1, 50, id, function() I.snd(false); M.put(o, key, 'pose', q[1]); A.changed() end, ok and q[3] or 'The game has no such move for this one')
            end
            yy = yy + 56
        end
        local lines = {
            {'n', 'How Big', u.asize .. '%', num('asize', -10, 40, 250), num('asize', 10, 40, 250)},
            {'d', 'Where It Stands', M.ASIDES, u.aside, function(v) M.put(o, key, 'aside', v) end, 'As you see it from the camera'},
            {'n', 'How Far Away', u.adist .. '%', num('adist', -10, 50, 400), num('adist', 10, 50, 400), 'More: further from them, not on top of them'},
            {'n', 'Seconds', ('%.1f'):format(u.asecs), function() M.put(o, key, 'asecs', U.clamp(u.asecs - 0.5, 2, 12)) end, function() M.put(o, key, 'asecs', U.clamp(u.asecs + 0.5, 2, 12)) end, 'How long it stays before it goes'},
            {'s', px, 'flames', 'Flames Round The Body', 'Its element wraps the character as it rises: fire, frost, lightning ...'},
        }
        for i, q in ipairs(lines) do line(yy, q, 'This Shield' .. (i + 40)); yy = yy + 23 end
    elseif M.tab == 'size' then
        local lines = {
            {'n', 'Size', u.size .. '%', num('size', -10, 50, 250), num('size', 10, 50, 250)},
            {'n', 'Height', u.tall .. '%', num('tall', -10, 50, 200), num('tall', 10, 50, 200)},
            {'n', 'Brightness', u.power .. '%', num('power', -10, 20, 100), num('power', 10, 20, 100)},
            u.shape == 'guard' and {'n', 'How Far It Leans', u.lean .. '%', num('lean', -25, 0, 150), num('lean', 25, 0, 150), '0%: it stands straight'} or {'n', 'Turning Speed', u.turn .. '%', num('turn', -25, 0, 400), num('turn', 25, 0, 400), PETS[u.shape] and '0%: they stand still, round whoever it is' or '0%: it doesn\'t turn'},
            not FLOATS[u.shape] and not PIC[u.shape] and u.shape ~= 'guard' and {'n', 'Pattern Size', math.floor(10000 / u.tile + 0.5) .. '%', num('tile', 50, 50, 300), num('tile', -50, 50, 300), 'How big its hexagons, stones, runes ... are'} or false,
            u.shape == 'phoenix' and {'s', px, 'flames', 'Flames Round The Body', 'Fire wraps the character as she rises'} or key == 'shadows' and PIC[u.shape] and {'d', 'Most At Once', {{4, 'Four'}, {6, 'Six'}, {8, 'Eight'}, {16, 'All Of Them'}}, u.crowd, function(v) M.put(o, key, 'crowd', v) end, 'Occultation gives up to 14. The number over your head still counts them all'} or MANY[u.shape] and {'d', 'How Many ' .. MANY[u.shape], {{1, 'One'}, {2, 'Two'}, {3, 'Three'}, {4, 'Four'}, {6, 'Six'}, {8, 'Eight'}}, u.plates, function(v) M.put(o, key, 'plates', v) end, key == 'shadows' and (u.shape == 'plates' or PIC[u.shape]) and 'For your shadows it\'s always as many as you have left' or nil} or nil,
            (tints(u.shape) or u.shape == 'guard') and {'n', 'Distance', u.dist .. '%', num('dist', -10, 50, 400), num('dist', 10, 50, 400), 'How far from them'} or nil,
        }
        for i = 1, 7 do local q = lines[i]; if q then line(yy, q, 'This Shield' .. (i + 10)); yy = yy + 23 end end
        yy = yy + 8
        p.lab(x + 12, yy + 7, 'Where It Is', 9.5, GOLD); yy = yy + 18
        local function to(k, d, lo, hi) return function() M.put(o, key, k, U.clamp(math.floor((u[k] + d) * 10 + 0.5) / 10, lo, hi)) end end
        line(yy, {'n', 'Higher Or Lower', ('%+.1f'):format(u.up):gsub('^%+0%.0$', '0'), to('up', -0.1, -3, 8), to('up', 0.1, -3, 8), 'In yalms, from where it would be'}, 'This Shield18'); yy = yy + 23
        line(yy, {'n', 'To The Side', u.side == 0 and '0' or ('%.1f %s'):format(math.abs(u.side), u.side < 0 and 'Left' or 'Right'), to('side', -0.1, -6, 6), to('side', 0.1, -6, 6), 'As you see it, whichever way the camera looks'}, 'This Shield19'); yy = yy + 23
        if u.up ~= 0 or u.side ~= 0 then line(yy, {'b', 'Where It Was', 'Put It Back', function() M.put(o, key, 'up', 0); M.put(o, key, 'side', 0); A.changed() end, 'In the middle, as it came'}, 'This Shield17'); yy = yy + 23 end
        p.lab(x + WD / 2, yy + 12, 'Or drag the gold ring you see on it', 9, {240, 240, 245}, 'c')
        p.lab(x + WD / 2, yy + 28, 'Ctrl + mouse wheel over that ring: bigger or smaller', 8.5, p.soft, 'c')
    elseif M.tab == 'sound' and SND then
        line(yy, {'s', S, 'sounds', 'Sounds', 'All of them: shields, the fallen, kills. Only in the window you\'re playing'}, 'This Shield100'); yy = yy + 23
        line(yy, {'n', 'Volume', S.volume .. '%', function() S.volume = U.clamp(S.volume - 5, 5, 100); SND.play('snap', S.volume / 100) end, function() S.volume = U.clamp(S.volume + 5, 5, 100); SND.play('snap', S.volume / 100) end, 'For all of them'}, 'This Shield101'); yy = yy + 25
        local dies, f = key:sub(1, 2) == 'x_', 'snd'
        if not dies then A.choices(p, x + 10, yy, WD - 20, 'shd_snds_', {{'snd', 'As It Comes', 'When it goes up'}, {'snde', 'As It Ends', 'When it wears off or breaks'}}, M.snd_of or 'snd', function(v) I.snd(false); M.snd_of = v; A.changed() end); yy = yy + 24; f = M.snd_of or 'snd' end
        p.lab(x + 12, yy + 7, 'Now: ' .. SND.name(u[f]), 8.5, p.soft); yy = yy + 17
        M.snd_page = M.snd_page or (dies and 'kill' or 'magic')
        A.choices(p, x + 10, yy, WD - 20, 'shd_sndg_', SND.GROUPS, M.snd_page, function(v) I.snd(false); M.snd_page, M.snd_at = v, 1; if v == 'mine' then SND.mine(true) end A.changed() end); yy = yy + 25
        local l = {'none'}
        if dies then l[2], l[3], l[4] = 'auto', 'blow', 'any' end
        if M.snd_page == 'mine' then for _, k in ipairs(SND.mine()) do l[#l + 1] = k end else for _, q in ipairs(SND.LIST) do if q[3] == M.snd_page then l[#l + 1] = q[1] end end end
        local whole = dies and (u.sndl ~= '' and u.snd == 'any')
        local rows = math.max(1, math.ceil(#l / 27)); M.snd_at = U.clamp(M.snd_at or 1, 1, rows)
        if rows > 1 then W.wheel = function(d) local n = U.clamp(M.snd_at + d, 1, rows); if n ~= M.snd_at then M.snd_at = n; A.changed() end end end
        for i = 1, math.min(27, #l - (M.snd_at - 1) * 27) do
            local k = l[i + (M.snd_at - 1) * 27]
            local xx, y2, id, on = x + 9 + (i - 1) % 3 * 96, yy + math.floor((i - 1) / 3) * 27, 'shd_snd_' .. i, u[f] == k
            local hot = p.hover == id
            p.icon(xx + 3, y2 + 3, 18, k ~= 'none' and PICS .. 'pick/' .. SND.pic(k) .. '.png' or nil, hot and p.hov or p.tile, false, {94, 25, on and GOLD or hot and p.bcol or p.edge, p.bg, xx, y2})
            p.lab(xx + 57, y2 + 12.5, A.cut(SND.name(k), 7.2, 68), 7.2, on and GOLD or {240, 240, 245}, 'c')
            p.hit(xx, y2, 94, 25, id, function() M.put(o, key, f, k); if k == 'none' then I.snd(true) elseif k == 'auto' or k == 'blow' or k == 'any' then I.snd(false); M.hear = os.clock() else SND.forget(); SND.play(k, S.volume / 100) end A.changed() end, k == 'none' and 'No sound' or k == 'auto' and 'Each way to go has a sound of its own. Click: hear it' or k == 'blow' and 'The sound goes with the element of the last blow, however it goes: fire, ice, thunder ... Click: hear one' or k == 'any' and 'Another sound each time: from those you ticked, or any of them. Click: hear one' or SND.name(k) .. '. Click: hear it, and use it' .. (dies and '. Right-click: one that Surprise picks from' or ''))
            if dies and k ~= 'none' and k ~= 'auto' and k ~= 'blow' and k ~= 'any' then
                if M.ticked(u.sndl, k) then p.fill(xx + 85, y2 + 3, 7, 7, {70, 200, 95}) end
                W.alts[id] = function() I.snd(M.ticked(u.sndl, k)); M.put(o, key, 'sndl', M.tick_it(u.sndl, k)); if M.look(o, key).sndl ~= '' then M.put(o, key, 'snd', 'any') end A.changed() end
            end
        end
        yy = yy + 9 * 27 + 4
        if rows > 1 then A.pager(p, x + 10, yy, WD - 20, 'shd_sndp', M.snd_at, rows, function(n) M.snd_at = n end); yy = yy + 20 end
        if M.snd_page == 'mine' and #l <= (dies and 4 or 1) then
            p.lab(x + WD / 2, yy - 110, 'None yet. Put a .wav or .mp3 in', 9, {240, 240, 245}, 'c'); p.lab(x + WD / 2, yy - 94, 'Windower/addons/Libra/sounds/mine', 9, GOLD, 'c'); p.lab(x + WD / 2, yy - 78, 'and come back to this page', 9, {240, 240, 245}, 'c')
        end
        p.lab(x + WD / 2, yy + 8, 'Any other of the game\'s, by its number:  //libra sound 3058', 8, p.soft, 'c')
    elseif key:sub(1, 2) == 'k_' then
        p.lab(x + WD / 2, yy + 16, 'Up when they fall, until they\'re up again', 9, {240, 240, 245}, 'c')
        p.lab(x + WD / 2, yy + 34, 'You, your party and others: a look for each', 8.5, p.soft, 'c')
        p.lab(x + WD / 2, yy + 50, 'What shows as they get up: Raised, under Reactions', 8.5, p.soft, 'c')
        yy = yy + 70
        line(yy, {'n', 'Size', u.size .. '%', num('size', -10, 50, 250), num('size', 10, 50, 250)}, 'This Shield11'); yy = yy + 23
        line(yy, {'b', 'Where It Is', u.up == 0 and u.side == 0 and 'Move It' or 'Moved', function() M.tab = 'size'; A.changed() end, 'Drag the gold ring on it, or set it under Size'}, 'This Shield18'); yy = yy + 23
        line(yy, {'s', px, 'number', 'Countdown', 'The seconds left over it, when they\'re known'}, 'This Shield20'); yy = yy + 23
        line(yy, {'b', 'As It Came', 'Put It Back', function() S.by[key] = nil; A.changed() end, 'As it was when you got it'}, 'This Shield21'); yy = yy + 23
    elseif key:sub(1, 2) == 'x_' then
        local function tenth(k, d, lo, hi) return function() M.put(o, key, k, U.clamp(math.floor((u[k] + d) * 10 + 0.5) / 10, lo, hi)) end end
        line(yy, {'s', px, 'gone', 'The Body Goes', 'Off: the body lies there as always, with only what\'s round it'}, 'This Shield90'); yy = yy + 23
        line(yy, {'s', S, 'names', 'Its Name Goes Too', 'The game leaves a name over the body for a while. Off: it stays'}, 'This Shield94'); yy = yy + 23
        line(yy, {'s', S, 'odin', 'Odin\'s Own Zantetsuken', 'When Odin himself kills with it: it freezes where it stands, his blade goes through, and the top half slides off. With all he does in the game as well. On its own: whatever is picked here for the others'}, 'This Shield98'); yy = yy + 23
        if u.go == 'cut' then line(yy, {'s', S, 'statue', 'It Stands Till It\'s Cut', 'It stops as the blow lands and stays on its feet, and is cut standing. Off: it falls first'}, 'This Shield93'); yy = yy + 23 end
        if u.go == 'shake' or u.go == 'lines' then line(yy, {'s', S, 'seize', 'It Freezes As It Falls', 'It begins to fall and stops there, and shakes and goes like that. Off: it falls all the way'}, 'This Shield93'); yy = yy + 23 end
        line(yy, {'d', 'How It Goes', M.GOES, u.go, function(v) M.put(o, key, 'go', v) end, 'What becomes of the body'}, 'This Shield97'); yy = yy + 23
        line(yy, {'d', 'It Starts', {{'now', 'At Once'}, {'falls', 'As It Falls'}}, u.start, function(v) M.put(o, key, 'start', v) end, 'At once: with the killing blow. As it falls: a moment later, when the game drops it'}, 'This Shield95'); yy = yy + 23
        line(yy, {'n', 'How Fast', u.pace .. '%', num('pace', -10, 50, 250), num('pace', 10, 50, 250), 'More: it\'s gone sooner. For every way to go, By Blow and Surprise too'}, 'This Shield96'); yy = yy + 23
        if u.way == 'set' then
            line(yy, {'n', 'Seconds', ('%.1f'):format(u.secs), tenth('secs', -0.2, 0.6, 6), tenth('secs', 0.2, 0.6, 6), 'From its death until it\'s gone. Most monsters are taken away by the game a few seconds after they die'}, 'This Shield91'); yy = yy + 23
            line(yy, {'n', 'It Starts After', ('%.1f'):format(u.gwait), tenth('gwait', -0.2, 0, 4), tenth('gwait', 0.2, 0, 4), 'How long until the body starts to dissolve'}, 'This Shield92'); yy = yy + 23
        end
        line(yy, {'b', 'As It Came', 'Put It Back', function() S.by[key] = nil; A.changed() end, 'As it was when you got it'}, 'This Shield93'); yy = yy + 31
        p.lab(x + WD / 2, yy + 10, 'It plays on the monster you target while this page', 8.5, p.soft, 'c')
        p.lab(x + WD / 2, yy + 26, 'is open, or on you when you have none', 8.5, p.soft, 'c')
        p.lab(x + WD / 2, yy + 46, 'When many die at once, the first four get everything', 8.5, p.soft, 'c')
        p.lab(x + WD / 2, yy + 62, 'and the others only dissolve', 8.5, p.soft, 'c')
    else
        local hit, sp = RULE[key] and not RULE[key][4], key:sub(1, 3) == 'sp:'
        local whens = hit and {M.WHEN[5]} or RULE[key] and {M.WHEN[1], M.WHEN[2], M.WHEN[3], M.WHEN[4]} or M.WHEN
        local lines = {
            {'d', 'Who Gets It', M.WHO, u.who, function(v) M.put(o, key, 'who', v) end},
            {'d', 'When It Shows', whens, u.when, function(v) M.put(o, key, 'when', v) end, sp and 'A Few Seconds: as the spell lands. The others: for as long as the buff it leaves is on' or nil},
        }
        local function add(q) lines[#lines + 1] = q end
        if hit or sp then add({'n', 'Seconds', ('%.1f'):format(u.secs), function() M.put(o, key, 'secs', U.clamp(u.secs - 0.5, 0.5, 15)) end, function() M.put(o, key, 'secs', U.clamp(u.secs + 0.5, 0.5, 15)) end, 'How long it stays up'}) end
        if not hit then
            add({'s', px, 'number', key == 'shadows' and 'Shadows Left, As A Number' or 'Countdown', key == 'shadows' and nil or 'The seconds left over it, from 99 down, when they\'re known'})
            if key == 'sleep' then add({'s', S, 'slump', 'Monsters Doze Off', 'A monster asleep closes its eyes, stops moving, sinks a little and breathes slowly. Works with this shield off too'}) end
            if key == 'sleep' and X.xiris and X.xiris.here() then add({'s', S, 'xiris', 'Works With XIris', 'XIris lets the game draw the one asleep: it has the game\'s plain light until it wakes up. For what\'s on the body and deaths too'}) end
            if key == 'petrify' then add({'s', S, 'still', 'Monsters Stand Still', 'A petrified monster doesn\'t move at all, as when it\'s terrorized. Works with this shield off too'}) end
            add({'s', px, 'icon', 'Icon Over It', 'The buff\'s own icon'})
            if not FLOATS[u.shape] and not PIC[u.shape] then add({'s', px, 'sink', 'Its Light Sinks With Time', 'Full at the start, empty at the end'}) end
        end
        if not FLOATS[u.shape] and not PIC[u.shape] then add({'s', px, 'crack', 'It Cracks', 'As it runs out, and with every hit it takes'}) end
        add({'s', px, 'random', 'A New Look Each Time', 'Shape, surface, color and ending are picked for you, another each time it comes up'})
        add({'b', 'Roll A Look', 'Surprise Me', function() local v = roll(u); for _, k in ipairs({'shape', 'surface', 'color', 'move', 'ends'}) do M.put(o, key, k, v[k]) end A.changed() end, 'Picks a look for you, once. Do it again until you like it'})
        add({'b', 'As It Came', 'Put It Back', function() S.by[key] = nil; A.changed() end, 'This shield as it was when you got it'})
        for i, q in ipairs(lines) do line(yy, q, 'This Shield' .. (i + 20)); yy = yy + 23 end
        yy = yy + 8
        p.lab(x + 12, yy + 8, 'It plays on you while this page is open, so', 8.5, p.soft)
        p.lab(x + 12, yy + 24, 'you see each change as you make it', 8.5, p.soft)
    end
end
-- which of them are on, as one choice: 'off', 'haste', 'some' (as they come), 'all', or 'own'
local function wants(kind, q) return kind == 'all' or kind == 'some' and q[6] or kind == 'haste' and q[1] == 'haste' or false end
function M.preset(o, kind)
    local S = M.set(o)
    S.on = kind ~= 'off'
    if kind == 'off' or kind == 'own' then return end
    for _, q in ipairs(M.RULES) do if q[3] ~= 'die' and q[3] ~= 'ko' and (M.look(o, q[1]).on and true or false) ~= (wants(kind, q) and true or false) then M.put(o, q[1], 'on', wants(kind, q) and true or false) end end
end
function M.preset_of(o)
    if not M.set(o).on then return 'off' end
    for _, kind in ipairs({'haste', 'some', 'all'}) do
        local same = true
        for _, q in ipairs(M.RULES) do if q[3] ~= 'die' and q[3] ~= 'ko' and (M.look(o, q[1]).on and true or false) ~= (wants(kind, q) and true or false) then same = false; break end end
        if same then return kind end
    end
    return 'own'
end
function M.kill_of(o)
    local S, a, b = M.set(o), M.look(o, 'x_mob'), M.look(o, 'x_nm')
    if not S.kills or not a.on and not b.on then return 'off' end
    local x, y = M.death_of(a), M.death_of(b)
    return a.on and b.on and x and x == y and x[1] or 'own'
end
function M.kill_set(o, look)
    local S = M.set(o)
    if look == 'off' then M.put(o, 'x_mob', 'on', false); M.put(o, 'x_nm', 'on', false); return end
    if look == 'own' then return end
    S.kills = true
    for _, k in ipairs({'x_mob', 'x_nm'}) do local w, was = dressed(k, 'x' .. look), M.look(o, k); w.on = true; w.up, w.side = was.up, was.side; if (look == 'boss' or look == 'crumble') and SND then w.snd = k == 'x_nm' and 'my:FF7 Boss.mp3' or 'my:FF7 Kill.mp3' end S.by[k] = w end
end
---- //libra sound <number>: any of the game's sounds, for the one picked on the Shields page. //libra sound on | off | <volume>%
function M.sound(o, args, msg, save)
    local S, a = M.set(o), (args[2] or ''):lower()
    if not SND then return end
    if a == 'on' or a == 'off' then S.sounds = a == 'on'
    elseif a:match('^%d+%%$') then S.volume = U.clamp(tonumber(a:sub(1, -2)), 5, 100)
    elseif a:match('^%d%d?%d?%d?%d?%d?$') then
        local k = 'se:' .. a:gsub('^0+(%d)', '%1')
        if not SND.play(k, S.volume / 100) then msg('The game has no sound ' .. a .. '.'); return end
        if M.pick and I.W() and I.W().open then M.put(o, M.pick, M.pick:sub(1, 2) ~= 'x_' and M.snd_of == 'snde' and 'snde' or 'snd', k); msg(M.name(M.pick) .. ' has that sound now.') end
    end
    save()
    if a == '' or a == 'on' or a == 'off' or a:match('%%$') then msg('Sounds for shields and kills: ' .. (S.sounds and 'on' or 'off') .. ', ' .. S.volume .. '%. //libra sound on | off | 40% | <number of a game sound>') end
end
---- //libra shield ...
function M.command(o, args, msg, save)
    local s = M.set(o)
    local a, b = (args[2] or ''):lower(), (args[3] or ''):lower()
    if a == 'on' or a == 'off' then s.on = a == 'on'
    elseif a ~= '' then
        local n = #args
        local last = args[n]:lower()
        local flip = (last == 'on' or last == 'off') and n > 2 and last or nil
        local want = G.norm(table.concat(args, '', 2, flip and n - 1 or n))
        local key
        for k, q in pairs(RULE) do if (G.norm(q[2]) == want or q[1] == want) and (not key or #k > 3 and k:sub(3, 3) ~= ':') then key = k end end
        if not key and M.spells()['sp:' .. want] then key = 'sp:' .. want end
        if not key then msg('No shield for "' .. table.concat(args, ' ', 2) .. '". They\'re all in //libra setup, Shields.'); return end
        local on = flip and flip == 'on' or not flip and not M.look(o, key).on
        M.put(o, key, 'on', on); save()
        msg(M.name(key) .. '\'s shield: ' .. (on and 'on' or 'off') .. '.'); return
    end
    save()
    msg('Shields: ' .. (s.on and 'on' or 'off') .. '. //libra shield on | off | <buff, ability or spell> on|off. Their looks are in //libra setup, Shields.')
end
return M

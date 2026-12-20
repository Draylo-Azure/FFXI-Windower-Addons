--[[
    Which job a monster is, by its name: Dynamis - Divergence, some orb battlefields and Master Trials.
    "WAR|DRK": the name only says it's one of the two. A * in front: a notorious monster.
    The list is from the Bars addon by Key, whose licence is:

Copyright (c) 2026, Key
All rights reserved.
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:
    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of Bars nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.
THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL Key BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]
return {
    -- DYNAMIS JOBS
    -- Volte NMs
    ["Volte Cleaver"] = "*WAR", ["Volte Crusader"] = "*PLD",
    ["Volte Communer"] = "*GEO", ["Volte Conductor"] = "*BRD",
    ["Volte Controller"] = "*SMN", ["Volte Duelist"] = "*RUN",
    ["Volte Erudite"] = "*SCH", ["Volte Fistfighter"] = "*MNK",
    ["Volte Highwind"] = "*DRG", ["Volte Illusionist"] = "*RDM",
    ["Volte Incanter"] = "*BLM", ["Volte Joiner"] = "*BLU",
    ["Volte Manipulator"] = "*PUP", ["Volte Mononofu"] = "*SAM",
    ["Volte Priest"] = "*WHM", ["Volte Reaper"] = "*DRK",
    ["Volte Sailor"] = "*COR", ["Volte Shinobi"] = "*NIN",
    ["Volte Sniper"] = "*RNG", ["Volte Trainer"] = "*BST",
    ["Volte Twirler"] = "*DNC", ["Volte Vagabond"] = "*THF",
    -- Standard Mobs
    -- WAR|DRK
    ["Squadron Berserker"] = "WAR|DRK", ["Regiment Berserker"] = "WAR|DRK",
    ["Squadron Skullcrusher"] = "WAR|DRK", ["Regiment Skullcrusher"] = "WAR|DRK",
    ["Squadron Ravager"] = "WAR|DRK", ["Regiment Ravager"] = "WAR|DRK",
    ["Squadron Weaponmaster"] = "WAR|DRK", ["Regiment Weaponmaster"] = "WAR|DRK",
    ["Squadron Fighter"] = "WAR|DRK", ["Regiment Fighter"] = "WAR|DRK",
    ["Squadron Hoplite"] = "WAR|DRK", ["Regiment Hoplite"] = "WAR|DRK",
    -- MNK|PUP
    ["Squadron Fistfighter"] = "MNK|PUP", ["Regiment Fistfighter"] = "MNK|PUP",
    ["Squadron Pugilist"] = "MNK|PUP", ["Regiment Pugilist"] = "MNK|PUP",
    ["Squadron Mendicant"] = "MNK|PUP", ["Regiment Mendicant"] = "MNK|PUP",
    ["Squadron Combatant"] = "MNK|PUP", ["Regiment Combatant"] = "MNK|PUP",
    ["Squadron Brother"] = "MNK|PUP", ["Regiment Brother"] = "MNK|PUP",
    ["Squadron Ascetic"] = "MNK|PUP", ["Regiment Ascetic"] = "MNK|PUP",
    -- THF|DNC
    ["Squadron Vandal"] = "THF|DNC", ["Regiment Vandal"] = "THF|DNC",
    ["Squadron Fleetfoot"] = "THF|DNC", ["Regiment Fleetfoot"] = "THF|DNC",
    ["Squadron Cutpurse"] = "THF|DNC", ["Regiment Cutpurse"] = "THF|DNC",
    ["Squadron Trickster"] = "THF|DNC", ["Regiment Trickster"] = "THF|DNC",
    ["Squadron Pickpocket"] = "THF|DNC", ["Regiment Pickpocket"] = "THF|DNC",
    ["Squadron Ruffian"] = "THF|DNC", ["Regiment Ruffian"] = "THF|DNC",
    -- BLM|GEO
    ["Squadron Arcanomancer"] = "BLM|GEO", ["Regiment Arcanomancer"] = "BLM|GEO",
    ["Squadron Evoker"] = "BLM|GEO", ["Regiment Evoker"] = "BLM|GEO",
    ["Squadron Invoker"] = "BLM|GEO", ["Regiment Invoker"] = "BLM|GEO",
    ["Squadron Magister"] = "BLM|GEO", ["Regiment Magister"] = "BLM|GEO",
    ["Squadron Magus"] = "BLM|GEO", ["Regiment Magus"] = "BLM|GEO",
    ["Squadron Magian"] = "BLM|GEO", ["Regiment Magian"] = "BLM|GEO",
    -- RDM|RUN
    ["Squadron Defiler"] = "RDM|RUN", ["Regiment Defiler"] = "RDM|RUN",
    ["Squadron Enchanter"] = "RDM|RUN", ["Regiment Enchanter"] = "RDM|RUN",
    ["Squadron Warlock"] = "RDM|RUN", ["Regiment Warlock"] = "RDM|RUN",
    ["Squadron Magician"] = "RDM|RUN", ["Regiment Magician"] = "RDM|RUN",
    ["Squadron Shaman"] = "RDM|RUN", ["Regiment Shaman"] = "RDM|RUN",
    ["Squadron Prognosticator"] = "RDM|RUN", ["Regiment Prognosticator"] = "RDM|RUN",
    -- PLD|DRG
    ["Squadron Banneret"] = "PLD|DRG", ["Regiment Banneret"] = "PLD|DRG",
    ["Squadron Knight"] = "PLD|DRG", ["Regiment Knight"] = "PLD|DRG",
    ["Squadron Stalwart"] = "PLD|DRG", ["Regiment Stalwart"] = "PLD|DRG",
    ["Squadron Cavalier"] = "PLD|DRG", ["Regiment Cavalier"] = "PLD|DRG",
    ["Squadron Chevalier"] = "PLD|DRG", ["Regiment Chevalier"] = "PLD|DRG",
    ["Squadron Champion"] = "PLD|DRG", ["Regiment Champion"] = "PLD|DRG",
    -- BST|RNG
    ["Squadron Animist"] = "BST|RNG", ["Regiment Animist"] = "BST|RNG",
    ["Squadron Tamer"] = "BST|RNG", ["Regiment Tamer"] = "BST|RNG",
    ["Squadron Hunter"] = "BST|RNG", ["Regiment Hunter"] = "BST|RNG",
    ["Squadron Harnesser"] = "BST|RNG", ["Regiment Harnesser"] = "BST|RNG",
    ["Squadron Domesticator"] = "BST|RNG", ["Regiment Domesticator"] = "BST|RNG",
    ["Squadron Empath"] = "BST|RNG", ["Regiment Empath"] = "BST|RNG",
    -- WHM|SMN
    ["Squadron Vivifier"] = "WHM|SMN", ["Regiment Vivifier"] = "WHM|SMN",
    ["Squadron Medic"] = "WHM|SMN", ["Regiment Medic"] = "WHM|SMN",
    ["Squadron Priest"] = "WHM|SMN", ["Regiment Priest"] = "WHM|SMN",
    ["Squadron Mender"] = "WHM|SMN", ["Regiment Mender"] = "WHM|SMN",
    ["Squadron Healer"] = "WHM|SMN", ["Regiment Healer"] = "WHM|SMN",
    ["Squadron Orisha"] = "WHM|SMN", ["Regiment Orisha"] = "WHM|SMN",
    -- BRD|SAM
    ["Squadron Flautist"] = "BRD|SAM", ["Regiment Flautist"] = "BRD|SAM",
    ["Squadron Troubador"] = "BRD|SAM", ["Regiment Troubador"] = "BRD|SAM",
    ["Squadron Minstrel"] = "BRD|SAM", ["Regiment Minstrel"] = "BRD|SAM",
    ["Squadron Balladeer"] = "BRD|SAM", ["Regiment Balladeer"] = "BRD|SAM",
    ["Squadron Joculator"] = "BRD|SAM", ["Regiment Joculator"] = "BRD|SAM",
    ["Squadron Minnesinger"] = "BRD|SAM", ["Regiment Minnesinger"] = "BRD|SAM",
    -- NIN|BLU
    ["Squadron Operative"] = "NIN|BLU", ["Regiment Operative"] = "NIN|BLU",
    ["Squadron Shinobi"] = "NIN|BLU", ["Regiment Shinobi"] = "NIN|BLU",
    ["Squadron Kagemusha"] = "NIN|BLU", ["Regiment Kagemusha"] = "NIN|BLU",
    ["Squadron Shadowstalker"] = "NIN|BLU", ["Regiment Shadowstalker"] = "NIN|BLU",
    ["Squadron Assassin"] = "NIN|BLU", ["Regiment Assassin"] = "NIN|BLU",
    ["Squadron Spy"] = "NIN|BLU", ["Regiment Spy"] = "NIN|BLU",
    -- COR|SCH
    ["Squadron Buccaneer"] = "COR|SCH", ["Regiment Buccaneer"] = "COR|SCH",
    ["Squadron Pirate"] = "COR|SCH", ["Regiment Pirate"] = "COR|SCH",
    ["Squadron Canoneer"] = "COR|SCH", ["Regiment Canoneer"] = "COR|SCH",
    ["Squadron Scallywag"] = "COR|SCH", ["Regiment Scallywag"] = "COR|SCH",
    ["Squadron Freebooter"] = "COR|SCH", ["Regiment Freebooter"] = "COR|SCH",
    ["Squadron Privateer"] = "COR|SCH", ["Regiment Privateer"] = "COR|SCH",
    -- NM Mobs
    -- WAR|DRK
    ["Berserker Commander"] = "*WAR|DRK", ["Berserker Leader"] = "*WAR|DRK",
    ["Skullcrusher Commander"] = "*WAR|DRK", ["Skullcrusher Leader"] = "*WAR|DRK",
    ["Ravager Commander"] = "*WAR|DRK", ["Ravager Leader"] = "*WAR|DRK",
    ["Weaponmaster Commander"] = "*WAR|DRK", ["Weaponmaster Leader"] = "*WAR|DRK",
    ["Fighter Commander"] = "*WAR|DRK", ["Fighter Leader"] = "*WAR|DRK",
    ["Hoplite Commander"] = "*WAR|DRK", ["Hoplite Leader"] = "*WAR|DRK",
    -- MNK|PUP
    ["Fistfighter Commander"] = "*MNK|PUP", ["Fistfighter Leader"] = "*MNK|PUP",
    ["Pugilist Commander"] = "*MNK|PUP", ["Pugilist Leader"] = "*MNK|PUP",
    ["Mendicant Commander"] = "*MNK|PUP", ["Mendicant Leader"] = "*MNK|PUP",
    ["Combatant Commander"] = "*MNK|PUP", ["Combatant Leader"] = "*MNK|PUP",
    ["Brother Commander"] = "*MNK|PUP", ["Brother Leader"] = "*MNK|PUP",
    ["Ascetic Commander"] = "*MNK|PUP", ["Ascetic Leader"] = "*MNK|PUP",
    -- THF|DNC
    ["Vandal Commander"] = "*THF|DNC", ["Vandal Leader"] = "*THF|DNC",
    ["Fleetfoot Commander"] = "*THF|DNC", ["Fleetfoot Leader"] = "*THF|DNC",
    ["Cutpurse Commander"] = "*THF|DNC", ["Cutpurse Leader"] = "*THF|DNC",
    ["Trickster Commander"] = "*THF|DNC", ["Trickster Leader"] = "*THF|DNC",
    ["Pickpocket Commander"] = "*THF|DNC", ["Pickpocket Leader"] = "*THF|DNC",
    ["Ruffian Commander"] = "*THF|DNC", ["Ruffian Leader"] = "*THF|DNC",
    -- BLM|GEO
    ["Arcanomancer Commander"] = "*BLM|GEO", ["Arcanomancer Leader"] = "*BLM|GEO",
    ["Evoker Commander"] = "*BLM|GEO", ["Evoker Leader"] = "*BLM|GEO",
    ["Invoker Commander"] = "*BLM|GEO", ["Invoker Leader"] = "*BLM|GEO",
    ["Magister Commander"] = "*BLM|GEO", ["Magister Leader"] = "*BLM|GEO",
    ["Magus Commander"] = "*BLM|GEO", ["Magus Leader"] = "*BLM|GEO",
    ["Magian Commander"] = "*BLM|GEO", ["Magian Leader"] = "*BLM|GEO",
    -- RDM|RUN
    ["Defiler Commander"] = "*RDM|RUN", ["Defiler Leader"] = "*RDM|RUN",
    ["Enchanter Commander"] = "*RDM|RUN", ["Enchanter Leader"] = "*RDM|RUN",
    ["Warlock Commander"] = "*RDM|RUN", ["Warlock Leader"] = "*RDM|RUN",
    ["Magician Commander"] = "*RDM|RUN", ["Magician Leader"] = "*RDM|RUN",
    ["Shaman Commander"] = "*RDM|RUN", ["Shaman Leader"] = "*RDM|RUN",
    ["Prognosticator Commander"] = "*RDM|RUN", ["Prognosticator Leader"] = "*RDM|RUN",
    -- PLD|DRG
    ["Banneret Commander"] = "*PLD|DRG", ["Banneret Leader"] = "*PLD|DRG",
    ["Knight Commander"] = "*PLD|DRG", ["Knight Leader"] = "*PLD|DRG",
    ["Stalwart Commander"] = "*PLD|DRG", ["Stalwart Leader"] = "*PLD|DRG",
    ["Cavalier Commander"] = "*PLD|DRG", ["Cavalier Leader"] = "*PLD|DRG",
    ["Chevalier Commander"] = "*PLD|DRG", ["Chevalier Leader"] = "*PLD|DRG",
    ["Champion Commander"] = "*PLD|DRG", ["Champion Leader"] = "*PLD|DRG",
    -- BST|RNG
    ["Animist Commander"] = "*BST|RNG", ["Animist Leader"] = "*BST|RNG",
    ["Tamer Commander"] = "*BST|RNG", ["Tamer Leader"] = "*BST|RNG",
    ["Hunter Commander"] = "*BST|RNG", ["Hunter Leader"] = "*BST|RNG",
    ["Harnesser Commander"] = "*BST|RNG", ["Harnesser Leader"] = "*BST|RNG",
    ["Domesticator Commander"] = "*BST|RNG", ["Domesticator Leader"] = "*BST|RNG",
    ["Empath Commander"] = "*BST|RNG", ["Empath Leader"] = "*BST|RNG",
    -- WHM|SMN
    ["Vivifier Commander"] = "*WHM|SMN", ["Vivifier Leader"] = "*WHM|SMN",
    ["Medic Commander"] = "*WHM|SMN", ["Medic Leader"] = "*WHM|SMN",
    ["Priest Commander"] = "*WHM|SMN", ["Priest Leader"] = "*WHM|SMN",
    ["Mender Commander"] = "*WHM|SMN", ["Mender Leader"] = "*WHM|SMN",
    ["Healer Commander"] = "*WHM|SMN", ["Healer Leader"] = "*WHM|SMN",
    ["Orisha Commander"] = "*WHM|SMN", ["Orisha Leader"] = "*WHM|SMN",
    -- BRD|SAM
    ["Flautist Commander"] = "*BRD|SAM", ["Flautist Leader"] = "*BRD|SAM",
    ["Troubador Commander"] = "*BRD|SAM", ["Troubador Leader"] = "*BRD|SAM",
    ["Minstrel Commander"] = "*BRD|SAM", ["Minstrel Leader"] = "*BRD|SAM",
    ["Balladeer Commander"] = "*BRD|SAM", ["Balladeer Leader"] = "*BRD|SAM",
    ["Joculator Commander"] = "*BRD|SAM", ["Joculator Leader"] = "*BRD|SAM",
    ["Minnesinger Commander"] = "*BRD|SAM", ["Minnesinger Leader"] = "*BRD|SAM",
    -- NIN|BLU
    ["Operative Commander"] = "*NIN|BLU", ["Operative Leader"] = "*NIN|BLU",
    ["Shinobi Commander"] = "*NIN|BLU", ["Shinobi Leader"] = "*NIN|BLU",
    ["Kagemusha Commander"] = "*NIN|BLU", ["Kagemusha Leader"] = "*NIN|BLU",
    ["Shadowstalker Commander"] = "*NIN|BLU", ["Shadowstalker Leader"] = "*NIN|BLU",
    ["Assassin Commander"] = "*NIN|BLU", ["Assassin Leader"] = "*NIN|BLU",
    ["Spy Commander"] = "*NIN|BLU", ["Spy Leader"] = "*NIN|BLU",
    -- COR|SCH
    ["Buccaneer Commander"] = "*COR|SCH", ["Buccaneer Leader"] = "*COR|SCH",
    ["Pirate Commander"] = "*COR|SCH", ["Pirate Leader"] = "*COR|SCH",
    ["Canoneer Commander"] = "*COR|SCH", ["Canoneer Leader"] = "*COR|SCH",
    ["Scallywag Commander"] = "*COR|SCH", ["Scallywag Leader"] = "*COR|SCH",
    ["Freebooter Commander"] = "*COR|SCH", ["Freebooter Leader"] = "*COR|SCH",
    ["Privateer Commander"] = "*COR|SCH", ["Privateer Leader"] = "*COR|SCH",
    -- ORB BCNM JOBS
    -- Demolition Squad
    ["Nephiyl Moatfiller"] = "BST", ["Nephiyl Keepcollapser"] = "MNK",
    ["Nephiyl Pinnacletosser"] = "RNG", ["Nephiyl Rampartbreacher"] = "WAR",
    -- Brothers D'Aurphe
    ["Disfaurit B D'Aurphe"] = "THF", ["Vaicoliaux B D'Aurphe"] = "WAR",
    ["Jeumouque B D'Aurphe"] = "RNG", ["Maldaramet B D'Aurphe"] = "BLM",
    -- Legion XI Comitatensis
    ["Centurio XI-I"] = "RNG", ["Hoplomachus XI-XXVI"] = "PLD",
    ["Retiarius XI-XIX"] = "BLM", ["Secutor XI-XXXII"] = "WAR",
    -- Grimshell Shocktroopers
    ["Ku'Tya Hotblood"] = "PLD", ["Ka'Nha Jabbertongue"] = "BLM",
    ["Yo'Bhu Hideousmask"] = "WAR", ["Bi'Fho Jestergrin"] = "THF",
    ["Ea'Tho Cruelheart"] = "DRK", ["Zo'Dha Legslicer"] = "WHM",
    -- Divine Punishers
    ["Aa Nawu the Thunderblade"] = "SAM", ["Cuu Doko the Blizzard"] = "WHM",
    ["Yoo Mihi the Haze"] = "NIN", ["Voo Tolu the Ghostfist"] = "MNK",
    ["Gii Jaha the Racous"] = "BRD", ["Zuu Xowu the Darksmoke"] = "BLM",
    -- Dismemberment Brigade
    ["Armsmaster Dekbuk"] = "WAR", ["Invulnerable Mazzgozz"] = "PLD",
    ["Keeneyed Aufwuf"] = "BLM", ["Longarmed Gottditt"] = "MNK",
    ["Mind's-eyed Klugwug"] = "RNG", ["Undefeatable Sappdapp"] = "DRK",
    -- Amphibian Assault
    ["Hyohh the Conchblower"] = "BRD", ["Pevv the Riverleaper"] = "DRG",
    ["Qull the Fallstopper"] = "MNK", ["Rauu the Whaleswooner"] = "WHM",
    -- Jungle Boogymen
    ["Cyaneous-toed Yallberry"] = "NIN", ["Virid-faced Shanberry"] = "THF",
    ["Vermillion-eared Noberry"] = "SMN", ["Sable-tongued Gonberry"] = "BLM",
    -- Kindred Spirits
    ["Count Andromalius"] = "DRK", ["Duke Amduscias"] = "BLM",
    ["Duke Dantalian"] = "SMN", ["Grand Marquis Chomiel"] = "WAR",
    -- MASTER TRIALS
    -- Black and White
    ["Helmwige"] = "RDM|RUN", ["Ortlinde"] = "RDM|RUN",
    ["Schwetleite"] = "RDM|RUN", ["Rossweisse"] = "WAR|PLD",
    ["Siegrune"] = "WAR|PLD", ["Gerhilde"] = "WAR|PLD",
    ["Brunhilde"] = "WAR|PLD", ["Waltraute"] = "BRD|WHM",
    ["Grimgerde"] = "BRD|WHM",
    -- Unafraid of the Dark
    ["Tzee Xicu the Manifest"] = "SMN|SCH", ["Bloodcrown Brradhod"] = "PLD|SAM",
    ["Za'Dha Adamantking"] = "WAR|WHM",
    -- Heroines' Combat II
    ["Iroha"] = "SAM|WHM", ["Lion"] = "THF|WAR",
    ["Prishe"] = "MNK|WHM", ["Nashmeira"] = "PUP",
    ["Lilisette"] = "DNC", ["Arciela"] = "RDM",
    -- Crystal Paradise
    ["Eald'narche"] = "BLM", ["Kam'lanaut"] = "RDM|WAR",
    ["Ark Angel HM"] = "WAR|NIN", ["Ark Angel EV"] = "PLD|WHM",
    ["Ark Angel TT"] = "BLM|DRK", ["Ark Angel MR"] = "BST|THF",
    ["Ark Angel GK"] = "SAM|DRG",
    -- SINISTER REIGN
    ["Ingrid"] = "WHM", ["Teodor"] = "BLM|DRK",
    ["Rosulatia"] = "BLM",
    -- Apply Range coloring to Distance number (most of the distance calculations come from DistancePlus)
}

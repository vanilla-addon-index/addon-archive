PallyPower_Version = "1.066-octo1"
  SLASH_PALLYPOWER1 = "/pp"
  SLASH_PALLYPOWER2 = "/pallypower"

 PallyPower_BlessingID = { };
PallyPower_BlessingID[0] = "Wisdom";
PallyPower_BlessingID[1] = "Might";
PallyPower_BlessingID[2] = "Salvation";
PallyPower_BlessingID[3] = "Light";
PallyPower_BlessingID[4] = "Kings";
PallyPower_BlessingID[5] = "Sanctuary";

PallyPower_BlessingTalentSearch = "Improved Blessing of (.*)";
PallyPower_BlessingSpellSearch = "Greater Blessing of (.*)";
PallyPower_Rank1 = "Rank 1"
PallyPower_RankSearch = "Rank (.*)"
PallyPower_Symbol = "Symbol of Kings"

-- _,class = UnitClass("player") returns....
PallyPower_Paladin = "PALADIN"

-- Used... ClassID .. ": Blessing of "..BlessingID
PallyPower_BuffFrameText = ": Blessing of "
PallyPower_Have = "Have: "
PallyPower_Need = "Need: "
PallyPower_NotHere = "Not Here: "
PallyPower_Dead = "Dead: "

PallyPower_BuffBarTitle = "Pally Buffs (%d)"

--- By Lines... Keep People the same, feel free to add yourself in the _Credits3 line if your localizing
--- And feel free to add a friend or two to special thanks
PallyPower_Credits1 = "Pally Power - by Aznamir"
PallyPower_Credits2 = "Version "..PallyPower_Version
PallyPower_Credits3 = "OctoWoW edition"
PallyPower_Credits4 = "Originally by Sneakyfoot of Resurrection of Nathrezim"
PallyPower_Credits5 = "Updated version for Turtle WoW, added Shamans, by Rake/Xerron"
PallyPower_Credits6 = "Special Thanks: Gnarf, Blackoz, Peaches"

-- Buff name, Class Name
PallyPower_CouldntFind = "Couldn't find a target for %s on %s!"

-- Buff name, Class name, Person Name
PallyPower_Casting = "Casting %s on %s (%s)"
-- Reporting
PallyPower_Assignments1 = "--- Paladin assignments ---"
PallyPower_Assignments2 = "--- end of assignments ---"

 PallyPower_ClassID = { };
PallyPower_ClassID[0] = "Warrior";
PallyPower_ClassID[1] = "Rogue";
PallyPower_ClassID[2] = "Priest";
PallyPower_ClassID[3] = "Druid";
PallyPower_ClassID[4] = "Paladin";
PallyPower_ClassID[5] = "Hunter";
PallyPower_ClassID[6] = "Mage";
PallyPower_ClassID[7] = "Warlock";
PallyPower_ClassID[8] = "Shaman";

--XML
PALLYPOWER_CLEAR = "Clear";
PALLYPOWER_REFRESH = "Refresh";
PALLYPOWER_OPTIONS = "Options";
PALLYPOWER_OPTIONS_TITLE = "Pally Power Options";
PALLYPOWER_OPTIONS_SCAN = "Scan Frequency (seconds):";
PALLYPOWER_OPTIONS_SCAN2 = "Poll Per Frame: ";
PALLYPOWER_OPTIONS_FEEDBACK_CHAT = "Show feedback in chat";
PALLYPOWER_OPTIONS_SMARTBUFFS = "Smart Buffs";

-- OctoWoW edition
PALLYPOWER_AUTO = "Auto";
PALLYPOWER_BINDING_BUFF = "Cast Next Needed Blessing";
PALLYPOWER_BINDING_AUTO = "Auto-Assign Blessings";
PALLYPOWER_OPTIONS_WARN = "Warn before my blessings run out";
PALLYPOWER_OPTIONS_WARNSECS = "Warning time (seconds):";
PALLYPOWER_OPTIONS_WARNSOUND = "Play a sound with the warning";
PALLYPOWER_OPTIONS_SOLOBAR = "Show the buff bar when not in a group";
PallyPower_SoloWheelHint = "Mouse wheel: choose your blessing";
-- Blessing name, Class name, seconds
PallyPower_ExpireWarn = "%s on %s runs out in %d sec";
-- Blessing name, Class name
PallyPower_CastFailed = "%s on %s did not land";
PallyPower_NothingToBuff = "No blessing is needed right now";
PallyPower_AutoNoGroup = "You are not in a group";
PallyPower_AutoNotLeader = "Only the leader or an assistant can auto-assign";
PallyPower_AutoNoPallys = "No paladins to assign";
-- number of paladins
PallyPower_AutoDone = "Blessings assigned for %d paladins";
-- version text
PallyPower_NewerVersion = "A newer PallyPower (%s) is in your group";
-- Class name, list of blessings
PallyPower_PrioLine = "%s: %s";
PallyPower_PrioReset = "Auto-assign order reset to defaults";
PallyPower_PrioBadClass = "Unknown class: %s";
PallyPower_PrioBadBlessing = "Unknown blessing: %s";
PallyPower_RightClickHint = "Right-click: normal blessing on one player";
PallyPower_BuffBarTitleNormal = "Pally Buffs";
PallyPower_ReportNothing = "Nothing";
PallyPower_ReportAll = "all classes";
PallyPower_BarHidden = "Buff bar hidden (/pp bar brings it back)";
PallyPower_BarShown = "Buff bar shown";
PallyPower_BarNotPally = "The buff bar is for paladins";
-- number of Symbols
PallyPower_SymbolsLow = "Only %d Symbols of Kings left";
PallyPower_SymbolsOut = "No Symbols of Kings left: left-click now casts the normal blessing";
-- Blessing name
PallyPower_NotLearned = "You have not learned Blessing of %s";
-- time left
PallyPower_GreaterLeft = "Greater Blessing: %s left";
PallyPower_Help = {
    "/pp - show or hide the assignment window",
    "/pp buff - cast the blessing that is needed most",
    "/pp auto - assign blessings to every paladin (leader or assistant)",
    "/pp prio - show the auto-assign order",
    "/pp prio <class> <blessings> - change it, /pp prio reset - defaults",
    "/pp report - post the assignments to your group",
    "/pp bar - show or hide the buff bar",
};

if (GetLocale() == "deDE") then
	-- by Nextorus @ EU-Alexstrasza (nexter@walsweer.de)
    PallyPower_BlessingID[0] = "Weisheit";
    PallyPower_BlessingID[1] = "Macht";
    PallyPower_BlessingID[2] = "Rettung";
    PallyPower_BlessingID[3] = "Lichts";
    PallyPower_BlessingID[4] = "K\195\182nige";
    PallyPower_BlessingID[5] = "Refugiums";

    PallyPower_BlessingTalentSearch = "Verbesserter Segen de[rs] (.*)";
    PallyPower_BlessingSpellSearch = "Gro\195\159er Segen de[rs] (.*)";

    PallyPower_Rank1 = "Rang 1";
    PallyPower_RankSearch = "Rang (.*)";
    PallyPower_Symbol = "Symbol der K\195\182nige"

    -- _,class = UnitClass("player") returns....
    PallyPower_Paladin = "PALADIN";

    -- Used... ClassID .. ": Segen des "..BlessingID
    PallyPower_BuffFrameText = ": Segen der ";
    PallyPower_BuffFrameText_Alt = ": Segen des ";
    PallyPower_Have = "Hat: ";
    PallyPower_Need = "Braucht: ";
    PallyPower_NotHere = "Nicht hier: ";
    PallyPower_Dead = "Tot: ";

    PallyPower_BuffBarTitle = "Pally Buffs (%d)";

    --- By Lines... Keep People the same, feel free to add yourself in the _Credits3 line if your localizing
    --- And feel free to add a friend or two to special thanks
    PallyPower_Credits1 = "Pally Power - von Gnarf aka Sneakyfoot";
    PallyPower_Credits2 = "Version "..PallyPower_Version;
    PallyPower_Credits3 = "Deutsche Lokalisierung von Nextorus";
    PallyPower_Credits4 = "Erstellt f\195\188r Resurrection auf Nathrezim";
    PallyPower_Credits5 = "Vielen Dank an: Falline, Indada, Pinch, Tir, Ossijeanne";
    PallyPower_Credits6 = "";

    -- Buff name, Class Name
    PallyPower_CouldntFind = "Konnte kein Ziel finden f\195\188r %s auf %s!";

    -- Buff name, Class name, Person Name
    PallyPower_Casting = "Spreche %s auf %s (%s)";

     PallyPower_ClassID = { };
    PallyPower_ClassID[0] = "Krieger";
    PallyPower_ClassID[1] = "Schurke";
    PallyPower_ClassID[2] = "Priester";
    PallyPower_ClassID[3] = "Druide";
    PallyPower_ClassID[4] = "Paladin";
    PallyPower_ClassID[5] = "J\195\164ger";
    PallyPower_ClassID[6] = "Magier";
    PallyPower_ClassID[7] = "Hexenmeister";
    PallyPower_ClassID[8] = "Schamane";

    -- XML Localization
    PALLYPOWER_CLEAR = "L\195\182schen";
    PALLYPOWER_REFRESH = "Neu abfragen";

    -- OctoWoW edition
    PALLYPOWER_BINDING_BUFF = "N\195\164chsten ben\195\182tigten Segen wirken";
    PALLYPOWER_BINDING_AUTO = "Segen automatisch zuweisen";
    PALLYPOWER_OPTIONS_WARN = "Warnen, bevor meine Segen auslaufen";
    PALLYPOWER_OPTIONS_WARNSECS = "Warnzeit (Sekunden):";
    PALLYPOWER_OPTIONS_WARNSOUND = "Warnung mit Ton";
    PALLYPOWER_OPTIONS_SOLOBAR = "Segensleiste auch ohne Gruppe zeigen";
    PallyPower_SoloWheelHint = "Mausrad: Segen w\195\164hlen";
    PallyPower_ExpireWarn = "%s auf %s l\195\164uft in %d Sek. aus";
    PallyPower_CastFailed = "%s auf %s ist nicht angekommen";
    PallyPower_NothingToBuff = "Gerade wird kein Segen gebraucht";
    PallyPower_AutoNoGroup = "Du bist in keiner Gruppe";
    PallyPower_AutoNotLeader = "Nur der Anf\195\188hrer oder ein Assistent kann automatisch zuweisen";
    PallyPower_AutoNoPallys = "Keine Paladine zum Zuweisen";
    PallyPower_AutoDone = "Segen f\195\188r %d Paladine zugewiesen";
    PallyPower_NewerVersion = "Eine neuere PallyPower-Version (%s) ist in deiner Gruppe";
    PallyPower_PrioReset = "Reihenfolge der automatischen Zuweisung zur\195\188ckgesetzt";
    PallyPower_PrioBadClass = "Unbekannte Klasse: %s";
    PallyPower_PrioBadBlessing = "Unbekannter Segen: %s";
    PallyPower_RightClickHint = "Rechtsklick: normaler Segen auf einen Spieler";
    PallyPower_ReportNothing = "Nichts";
    PallyPower_ReportAll = "alle Klassen";
    PallyPower_BarHidden = "Segensleiste ausgeblendet (/pp bar zeigt sie wieder)";
    PallyPower_BarShown = "Segensleiste eingeblendet";
    PallyPower_BarNotPally = "Die Segensleiste gibt es nur f\195\188r Paladine";
    PallyPower_SymbolsLow = "Nur noch %d Symbole der K\195\182nige";
    PallyPower_SymbolsOut = "Keine Symbole der K\195\182nige mehr: Linksklick wirkt jetzt den normalen Segen";
    PallyPower_NotLearned = "Diesen Segen hast du nicht gelernt: %s";
    PallyPower_GreaterLeft = "Gro\195\159er Segen: noch %s";
    PallyPower_Help = {
        "/pp - Zuweisungsfenster ein- oder ausblenden",
        "/pp buff - den am meisten ben\195\182tigten Segen wirken",
        "/pp auto - allen Paladinen Segen zuweisen (Anf\195\188hrer oder Assistent)",
        "/pp prio - Reihenfolge der automatischen Zuweisung anzeigen",
        "/pp prio <Klasse> <Segen> - \195\164ndern, /pp prio reset - Standard",
        "/pp report - Zuweisungen in die Gruppe posten",
        "/pp bar - Segensleiste ein- oder ausblenden",
    };
elseif (GetLocale() == "frFR") then

-- by Gagou @ EU-Drek'Thar (thomas@ranchon.org)
    PallyPower_BlessingID = { };
    PallyPower_BlessingID[0] = "de sagesse";
    PallyPower_BlessingID[1] = "de puissance";
    PallyPower_BlessingID[2] = "de salut";
    PallyPower_BlessingID[3] = "de lumi\195\168re";
    PallyPower_BlessingID[4] = "des rois";
    PallyPower_BlessingID[5] = "du sanctuaire";
    
    PallyPower_BlessingTalentSearch = "B\195\169n\195\169diction (.*) am\195\169lior\195\169e";
    PallyPower_BlessingSpellSearch = "B\195\169n\195\169diction (.*) sup\195\169rieure";
    PallyPower_Rank1 = "Rang 1"
    PallyPower_RankSearch = "Rang (.*)"
    PallyPower_Symbol = "Symbole des rois"
    
    -- _,class = UnitClass("player") returns....
    PallyPower_Paladin = "PALADIN"
    
    -- Used... ClassID .. ": B\195\169n\195\169diction de "..BlessingID
    PallyPower_BuffFrameText = ": B\195\169n\195\169diction de "
    PallyPower_Have = "A : "
    PallyPower_Need = "Besoin : "
    PallyPower_NotHere = "Pas ici : "
    PallyPower_Dead = "Mort : "
    
    PallyPower_BuffBarTitle = "Pally Buffs (%d)"
    
    --- By Lines... Keep People the same, feel free to add yourself in the _Credits3 line if your localizing
    --- And feel free to add a friend or two to special thanks
    PallyPower_Credits1 = "Pally Power - by Gnarf aka Sneakyfoot"
    PallyPower_Credits2 = "Version "..PallyPower_Version
    PallyPower_Credits3 = "Localisation Francaise par Gagou"
    PallyPower_Credits4 = "Made for Resurrection of Nathrezim"
    PallyPower_Credits5 = "Special Thanks: Falline, Indada, Pinch, Tir"
    PallyPower_Credits6 = ""

    -- Buff name, Class Name
    PallyPower_CouldntFind = "Ne peut trouver une cible pour b\195\169n\195\169diction %s sur %s!"
    
    -- Buff name, Class name, Person Name
    PallyPower_Casting = "Lance b\195\169n\195\169diction %s sur %s (%s)"
    
    
     PallyPower_ClassID = { };
    PallyPower_ClassID[0] = "Guerrier";
    PallyPower_ClassID[1] = "Voleur";
    PallyPower_ClassID[2] = "Pr\195\170tre";
    PallyPower_ClassID[3] = "Druide";
    PallyPower_ClassID[4] = "Paladin";
    PallyPower_ClassID[5] = "Chasseur";
    PallyPower_ClassID[6] = "Mage";
    PallyPower_ClassID[7] = "D\195\169moniste";
    PallyPower_ClassID[8] = "Chamane";
    
    --XML
    PALLYPOWER_CLEAR = "Nettoyer";
    PALLYPOWER_REFRESH = "Rafraichir";

    -- OctoWoW edition
    PALLYPOWER_BINDING_BUFF = "Lancer la prochaine b\195\169n\195\169diction n\195\169cessaire";
    PALLYPOWER_BINDING_AUTO = "Attribuer les b\195\169n\195\169dictions automatiquement";
    PALLYPOWER_OPTIONS_WARN = "Pr\195\169venir avant la fin de mes b\195\169n\195\169dictions";
    PALLYPOWER_OPTIONS_WARNSECS = "D\195\169lai d'alerte (secondes) :";
    PALLYPOWER_OPTIONS_WARNSOUND = "Jouer un son avec l'alerte";
    PALLYPOWER_OPTIONS_SOLOBAR = "Afficher la barre hors d'un groupe";
    PallyPower_SoloWheelHint = "Molette : choisir la b\195\169n\195\169diction";
    PallyPower_ExpireWarn = "B\195\169n\195\169diction %s sur %s : fin dans %d s";
    PallyPower_CastFailed = "B\195\169n\195\169diction %s sur %s : \195\169chec";
    PallyPower_NothingToBuff = "Aucune b\195\169n\195\169diction n\195\169cessaire pour le moment";
    PallyPower_AutoNoGroup = "Vous n'\195\170tes pas dans un groupe";
    PallyPower_AutoNotLeader = "Seul le chef ou un assistant peut attribuer automatiquement";
    PallyPower_AutoNoPallys = "Aucun paladin \195\160 qui attribuer";
    PallyPower_AutoDone = "B\195\169n\195\169dictions attribu\195\169es pour %d paladins";
    PallyPower_NewerVersion = "Une version plus r\195\169cente de PallyPower (%s) est dans votre groupe";
    PallyPower_PrioReset = "Ordre d'attribution automatique r\195\169initialis\195\169";
    PallyPower_PrioBadClass = "Classe inconnue : %s";
    PallyPower_PrioBadBlessing = "B\195\169n\195\169diction inconnue : %s";
    PallyPower_RightClickHint = "Clic droit : b\195\169n\195\169diction normale sur un joueur";
    PallyPower_ReportNothing = "Rien";
    PallyPower_ReportAll = "toutes les classes";
    PallyPower_BarHidden = "Barre de b\195\169n\195\169dictions masqu\195\169e (/pp bar pour la r\195\169afficher)";
    PallyPower_BarShown = "Barre de b\195\169n\195\169dictions affich\195\169e";
    PallyPower_BarNotPally = "La barre de b\195\169n\195\169dictions est r\195\169serv\195\169e aux paladins";
    PallyPower_SymbolsLow = "Plus que %d Symboles des rois";
    PallyPower_SymbolsOut = "Plus de Symboles des rois : le clic gauche lance la b\195\169n\195\169diction normale";
    PallyPower_NotLearned = "Vous n'avez pas appris la b\195\169n\195\169diction %s";
    PallyPower_GreaterLeft = "B\195\169n\195\169diction sup\195\169rieure : encore %s";
    PallyPower_Help = {
        "/pp - afficher ou masquer la fen\195\170tre d'attribution",
        "/pp buff - lancer la b\195\169n\195\169diction la plus n\195\169cessaire",
        "/pp auto - attribuer les b\195\169n\195\169dictions \195\160 tous les paladins (chef ou assistant)",
        "/pp prio - afficher l'ordre d'attribution automatique",
        "/pp prio <classe> <b\195\169n\195\169dictions> - le modifier, /pp prio reset - par d\195\169faut",
        "/pp report - annoncer les attributions au groupe",
        "/pp bar - afficher ou masquer la barre de b\195\169n\195\169dictions",
    };

end

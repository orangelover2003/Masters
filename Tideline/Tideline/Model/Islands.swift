import Foundation
import simd

/// A life mapped as eight islands on one sea chart.
enum IslandID: String, CaseIterable, Codable, Identifiable, Hashable {
    case harbour, rockpools, pier, shipyard, hearthCove, farShore, sunlitBay, lighthouse

    var id: String { rawValue }

    /// The seven islands of moments, in the order a life usually runs.
    static let moments: [IslandID] = [.harbour, .rockpools, .pier, .shipyard, .hearthCove, .farShore, .sunlitBay]

    static let lanternsPerIsland = 5
    static let islandsToOpenLighthouse = 4

    func name(_ l: Language) -> String {
        switch self {
        case .harbour: return l.pick("The Harbour", "Yr Harbwr")
        case .rockpools: return l.pick("Rockpools", "Pyllau'r Creigiau")
        case .pier: return l.pick("The Pier", "Y Pier")
        case .shipyard: return l.pick("The Shipyard", "Yr Iard Longau")
        case .hearthCove: return l.pick("Hearth Cove", "Cilfach yr Aelwyd")
        case .farShore: return l.pick("The Far Shore", "Y Lan Bell")
        case .sunlitBay: return l.pick("Sunlit Bay", "Bae'r Haul")
        case .lighthouse: return l.pick("The Lighthouse", "Y Goleudy")
        }
    }

    func chapter(_ l: Language) -> String {
        switch self {
        case .harbour: return l.pick("Where it all began: family, first home, the street", "Lle dechreuodd y cyfan: teulu, cartref cyntaf, y stryd")
        case .rockpools: return l.pick("Childhood: games, school, mischief", "Plentyndod: chwarae, ysgol, direidi")
        case .pier: return l.pick("Young years: music, friends, first love", "Blynyddoedd ifanc: cerddoriaeth, ffrindiau, cariad cyntaf")
        case .shipyard: return l.pick("Work and purpose", "Gwaith a phwrpas")
        case .hearthCove: return l.pick("Love, partners, children, family life", "Cariad, partneriaid, plant, bywyd teulu")
        case .farShore: return l.pick("Journeys, moves, adventures, service", "Teithiau, symud, anturiaethau, gwasanaeth")
        case .sunlitBay: return l.pick("Small joys: food, music, pets, hobbies", "Pleserau bach: bwyd, cerddoriaeth, anifeiliaid, diddordebau")
        case .lighthouse: return l.pick("Looking back: meaning, pride, advice", "Edrych yn ôl: ystyr, balchder, cyngor")
        }
    }

    /// A warm fallback chapter title, used until their own details give us a better one.
    func defaultTitle(_ l: Language) -> String {
        switch self {
        case .harbour: return l.pick("Where It All Began", "Lle Dechreuodd y Cyfan")
        case .rockpools: return l.pick("Tadpoles & Scraped Knees", "Penbyliaid a Phengliniau")
        case .pier: return l.pick("Saturday Nights", "Nosweithiau Sadwrn")
        case .shipyard: return l.pick("Good Honest Work", "Gwaith Gonest")
        case .hearthCove: return l.pick("Home Fires", "Tân yr Aelwyd")
        case .farShore: return l.pick("Over the Water", "Dros y Dŵr")
        case .sunlitBay: return l.pick("Small Joys", "Pleserau Bach")
        case .lighthouse: return l.pick("Looking Back", "Edrych yn Ôl")
        }
    }

    /// One question at a time, 18 words or fewer, concrete and sensory. Never a test.
    func questions(_ l: Language) -> [String] {
        switch (self, l) {
        case (.harbour, .english): return [
            "What could you see from the window of the house you grew up in?",
            "What did the kitchen smell like when you were small?",
            "Who lived next door, and what were they like?",
            "What sounds did your street make in the morning?",
            "Where did you sit by the fire on a cold evening?",
            "What was bath night like in your house?",
            "Who used to tuck you in at night?"]
        case (.harbour, .welsh): return [
            "Beth allech chi ei weld o ffenest y tŷ lle cawsoch eich magu?",
            "Sut oedd arogl y gegin pan oeddech chi'n fach?",
            "Pwy oedd yn byw drws nesaf, a sut rai oedden nhw?",
            "Pa synau oedd ar eich stryd chi yn y bore?",
            "Ble oeddech chi'n eistedd wrth y tân ar noson oer?",
            "Sut beth oedd noson bath yn eich tŷ chi?",
            "Pwy fyddai'n eich rhoi chi yn eich gwely gyda'r nos?"]
        case (.rockpools, .english): return [
            "What games did you play outside when you were small?",
            "Where was your favourite hiding place?",
            "What did your school look like from the outside?",
            "Who was your partner in mischief?",
            "What sweets did you spend your pennies on?",
            "What did you collect when you were small?",
            "What did the park or the beach look like on a summer's day?"]
        case (.rockpools, .welsh): return [
            "Pa gemau oeddech chi'n eu chwarae tu allan pan oeddech chi'n fach?",
            "Ble oedd eich hoff le i guddio?",
            "Sut olwg oedd ar eich ysgol o'r tu allan?",
            "Pwy oedd eich partner mewn direidi?",
            "Ar ba losin oeddech chi'n gwario'ch ceiniogau?",
            "Beth oeddech chi'n ei gasglu pan oeddech chi'n fach?",
            "Sut olwg oedd ar y parc neu'r traeth ar ddiwrnod o haf?"]
        case (.pier, .english): return [
            "Where did you go with your friends on a Saturday night?",
            "What music made you want to get up and dance?",
            "What did you wear when you went somewhere special?",
            "Who was your best friend when you were young?",
            "Tell me about the first time someone caught your eye.",
            "Where did young people meet each other in your town?",
            "What was the best film you saw at the pictures?"]
        case (.pier, .welsh): return [
            "I ble oeddech chi'n mynd gyda'ch ffrindiau ar nos Sadwrn?",
            "Pa gerddoriaeth oedd yn gwneud i chi fod eisiau dawnsio?",
            "Beth oeddech chi'n ei wisgo i fynd i rywle arbennig?",
            "Pwy oedd eich ffrind gorau pan oeddech chi'n ifanc?",
            "Dywedwch wrtha i am y tro cyntaf i rywun ddal eich llygad.",
            "Ble oedd pobl ifanc yn cwrdd yn eich tref chi?",
            "Beth oedd y ffilm orau welsoch chi yn y pictiwrs?"]
        case (.shipyard, .english): return [
            "Tell me about your first job. Who worked alongside you?",
            "What did your hands do all day at work?",
            "What did you wear for work?",
            "What was the first thing you bought with your wages?",
            "Who taught you the most at work?",
            "What were you good at that other people relied on?",
            "What did the place you worked sound like?"]
        case (.shipyard, .welsh): return [
            "Dywedwch wrtha i am eich swydd gyntaf. Pwy oedd yn gweithio wrth eich ochr?",
            "Beth oedd eich dwylo'n ei wneud drwy'r dydd yn y gwaith?",
            "Beth oeddech chi'n ei wisgo i'r gwaith?",
            "Beth oedd y peth cyntaf brynoch chi gyda'ch cyflog?",
            "Pwy ddysgodd fwyaf i chi yn y gwaith?",
            "Beth oeddech chi'n dda am ei wneud, yr oedd eraill yn dibynnu arno?",
            "Sut sŵn oedd yn y lle roeddech chi'n gweithio?"]
        case (.hearthCove, .english): return [
            "How did you meet someone who mattered to you?",
            "What did your first home together look like?",
            "What was a Sunday like in your house?",
            "What song makes you think of someone you love?",
            "What did you cook that everybody asked for?",
            "What made your children laugh?",
            "Where did the family gather at Christmas?"]
        case (.hearthCove, .welsh): return [
            "Sut wnaethoch chi gwrdd â rhywun oedd yn bwysig i chi?",
            "Sut olwg oedd ar eich cartref cyntaf gyda'ch gilydd?",
            "Sut beth oedd dydd Sul yn eich tŷ chi?",
            "Pa gân sy'n gwneud i chi feddwl am rywun rydych chi'n ei garu?",
            "Beth oeddech chi'n ei goginio yr oedd pawb yn gofyn amdano?",
            "Beth oedd yn gwneud i'ch plant chwerthin?",
            "Ble oedd y teulu'n dod at ei gilydd adeg y Nadolig?"]
        case (.farShore, .english): return [
            "Tell me about a journey you'll never forget.",
            "What was the furthest you ever travelled from home?",
            "What did you pack when you went somewhere new?",
            "Tell me about a place that felt strange at first.",
            "Who did you meet along the way?",
            "What did you see out of the train window?",
            "Tell me about a time you were brave."]
        case (.farShore, .welsh): return [
            "Dywedwch wrtha i am daith na wnewch chi fyth ei hanghofio.",
            "Beth oedd y pellaf i chi deithio erioed o adref?",
            "Beth wnaethoch chi ei bacio wrth fynd i rywle newydd?",
            "Dywedwch wrtha i am le oedd yn teimlo'n ddieithr ar y dechrau.",
            "Pwy wnaethoch chi eu cwrdd ar y ffordd?",
            "Beth welsoch chi drwy ffenest y trên?",
            "Dywedwch wrtha i am adeg pan oeddech chi'n ddewr."]
        case (.sunlitBay, .english): return [
            "Is there a smell that always makes you smile?",
            "What is your favourite thing to eat?",
            "Tell me about an animal you loved.",
            "What song do you still know all the words to?",
            "What did you love doing on a lazy afternoon?",
            "What flowers would you put in a vase?",
            "What makes a perfect cup of tea?"]
        case (.sunlitBay, .welsh): return [
            "Oes yna arogl sydd bob amser yn gwneud i chi wenu?",
            "Beth yw eich hoff beth i'w fwyta?",
            "Dywedwch wrtha i am anifail roeddech chi'n ei garu.",
            "Pa gân ydych chi'n dal i wybod pob gair ohoni?",
            "Beth oeddech chi'n hoffi ei wneud ar brynhawn diog?",
            "Pa flodau fyddech chi'n eu rhoi mewn fâs?",
            "Beth sy'n gwneud paned perffaith?"]
        case (.lighthouse, .english): return [
            "What are you proudest of?",
            "What is the hardest thing you came through?",
            "What would you tell your younger self?",
            "What do you hope people remember about you?",
            "What would you like to say to those who come after you?"]
        case (.lighthouse, .welsh): return [
            "Beth ydych chi fwyaf balch ohono?",
            "Beth yw'r peth anoddaf i chi ddod drwyddo?",
            "Beth fyddech chi'n ei ddweud wrth eich hunan iau?",
            "Beth ydych chi'n gobeithio y bydd pobl yn ei gofio amdanoch chi?",
            "Beth hoffech chi ei ddweud wrth y rhai sy'n dod ar eich ôl?"]
        }
    }

    /// Short headings for the Letter Forward, one per Lighthouse question.
    static func letterHeadings(_ l: Language) -> [String] {
        [l.pick("What I'm proudest of", "Yr hyn rwy fwyaf balch ohono"),
         l.pick("The hardest thing I came through", "Y peth anoddaf i mi ddod drwyddo"),
         l.pick("What I'd tell my younger self", "Beth fyddwn i'n ei ddweud wrth fy hunan iau"),
         l.pick("What I hope you'll remember", "Beth rwy'n gobeithio y byddwch chi'n ei gofio"),
         l.pick("For those who come after", "I'r rhai sy'n dod ar fy ôl")]
    }

    /// Errorless fallback: an easy either/or for a short or unsure answer.
    func eitherOr(_ l: Language) -> [String] {
        switch (self, l) {
        case (.harbour, .english): return ["Was it more of a town or the countryside?", "Was the house busy and noisy, or quiet?", "Was it a terraced street, or houses with gardens?"]
        case (.harbour, .welsh): return ["Ai tref oedd hi, neu gefn gwlad?", "Oedd y tŷ yn brysur a swnllyd, neu'n dawel?", "Ai stryd o dai teras oedd hi, neu dai gyda gerddi?"]
        case (.rockpools, .english): return ["Did you play more indoors or outdoors?", "Were you more of a quiet child or a lively one?", "Was school a short walk, or a bus ride?"]
        case (.rockpools, .welsh): return ["Oeddech chi'n chwarae mwy tu mewn neu tu allan?", "Oeddech chi'n blentyn tawel neu'n blentyn bywiog?", "Oedd yr ysgol yn agos, neu'n daith bws i ffwrdd?"]
        case (.pier, .english): return ["Was it more dances, or the pictures?", "Were you one for a crowd, or just a few friends?", "Was the music on the radio, or played live?"]
        case (.pier, .welsh): return ["Ai dawnsfeydd oedd hi, neu'r pictiwrs?", "Oeddech chi'n hoffi criw mawr, neu ychydig o ffrindiau?", "Oedd y gerddoriaeth ar y radio, neu'n fyw?"]
        case (.shipyard, .english): return ["Was it more indoors or outdoors work?", "Was it work with lots of people, or quieter on your own?", "Was it a big place, or a small one?"]
        case (.shipyard, .welsh): return ["Ai gwaith tu mewn oedd e, neu tu allan?", "Oeddech chi'n gweithio gyda llawer o bobl, neu ar eich pen eich hun?", "Ai lle mawr oedd e, neu le bach?"]
        case (.hearthCove, .english): return ["Was it a big family, or a small one?", "Were Sundays busy, or a day of rest?", "Was home in the town, or out in the country?"]
        case (.hearthCove, .welsh): return ["Ai teulu mawr oedd e, neu un bach?", "Oedd dydd Sul yn brysur, neu'n ddiwrnod o orffwys?", "Oedd y cartref yn y dref, neu yng nghefn gwlad?"]
        case (.farShore, .english): return ["Was it by train, by boat, or by road?", "Was it a holiday, or a move for good?", "Was it somewhere warm, or somewhere cold?"]
        case (.farShore, .welsh): return ["Ai ar drên, ar long, neu ar y ffordd?", "Ai gwyliau oedd e, neu symud am byth?", "Ai rhywle cynnes oedd e, neu rywle oer?"]
        case (.sunlitBay, .english): return ["Are you more of a tea person, or coffee?", "Do you prefer the seaside or the hills?", "Were you more for dogs, or for cats?"]
        case (.sunlitBay, .welsh): return ["Ydych chi'n fwy o berson te, neu goffi?", "Pa un sydd orau gennych chi, glan y môr neu'r bryniau?", "Oeddech chi'n hoffi cŵn, neu gathod?"]
        case (.lighthouse, .english): return ["Is it something you made, or someone you helped?", "Was it a long time ago, or more recent?", "Would it be something kind, or something brave?"]
        case (.lighthouse, .welsh): return ["Ai rhywbeth wnaethoch chi, neu rywun wnaethoch chi ei helpu?", "Oedd e amser maith yn ôl, neu'n fwy diweddar?", "Fyddai e'n rhywbeth caredig, neu'n rhywbeth dewr?"]
        }
    }

    /// Words that let the storyteller choose a shore by voice: "Let's go to the Pier".
    var spokenAliases: [String] {
        switch self {
        case .harbour: return ["harbour", "harbor", "harbwr"]
        case .rockpools: return ["rockpool", "rock pool", "rockpools", "rock pools", "pyllau", "creigiau"]
        case .pier: return ["pier"]
        case .shipyard: return ["shipyard", "ship yard", "iard"]
        case .hearthCove: return ["hearth", "cove", "aelwyd", "cilfach"]
        case .farShore: return ["far shore", "shore", "lan bell"]
        case .sunlitBay: return ["sunlit", "bay", "sunny", "haul"]
        case .lighthouse: return ["lighthouse", "light house", "goleudy"]
        }
    }

    // MARK: Sea chart geometry

    /// Position on the chart (x, z). The voyage winds from the near harbour to the far lighthouse.
    var chartPosition: SIMD2<Float> {
        switch self {
        case .harbour: return [-13.5, 10.5]
        case .rockpools: return [-2.5, 13.0]
        case .pier: return [9.5, 8.5]
        case .shipyard: return [15.5, -1.5]
        case .hearthCove: return [3.0, 0.5]
        case .farShore: return [-12.5, -3.0]
        case .sunlitBay: return [-4.0, -12.5]
        case .lighthouse: return [11.0, -15.5]
        }
    }

    var radius: Float {
        switch self {
        case .harbour: return 4.2
        case .rockpools: return 3.3
        case .pier: return 3.4
        case .shipyard: return 4.0
        case .hearthCove: return 4.4
        case .farShore: return 4.6
        case .sunlitBay: return 3.8
        case .lighthouse: return 3.0
        }
    }

    var peak: Float {
        switch self {
        case .harbour: return 1.6
        case .rockpools: return 1.1
        case .pier: return 1.2
        case .shipyard: return 1.3
        case .hearthCove: return 2.0
        case .farShore: return 3.6
        case .sunlitBay: return 1.5
        case .lighthouse: return 2.2
        }
    }

    /// Grass tint for each island, so every chapter has its own character on the chart.
    var grass: SIMD3<Float> {
        switch self {
        case .harbour: return [0.30, 0.46, 0.30]
        case .rockpools: return [0.36, 0.50, 0.34]
        case .pier: return [0.40, 0.52, 0.32]
        case .shipyard: return [0.33, 0.42, 0.30]
        case .hearthCove: return [0.42, 0.55, 0.30]
        case .farShore: return [0.24, 0.40, 0.32]
        case .sunlitBay: return [0.55, 0.60, 0.30]
        case .lighthouse: return [0.32, 0.44, 0.34]
        }
    }

    var seed: UInt64 {
        switch self {
        case .harbour: return 11
        case .rockpools: return 23
        case .pier: return 37
        case .shipyard: return 41
        case .hearthCove: return 53
        case .farShore: return 67
        case .sunlitBay: return 79
        case .lighthouse: return 97
        }
    }
}

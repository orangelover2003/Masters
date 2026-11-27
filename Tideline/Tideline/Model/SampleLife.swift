import Foundation

/// A sample voyage for trying Tideline: Glenys, from Splott in Cardiff.
/// Four islands glow, so the Lighthouse is open, and a message from her daughter is waiting.
enum SampleLife {

    static func make(language: Language) -> LifeJournal {
        var j = LifeJournal()
        j.storytellerName = "Glenys Morgan"
        j.place = "Cardiff"
        j.language = language
        j.familyContact = "Sian"
        j.consentGiven = Date()
        j.lastWeeklyConsent = Date()
        j.isSample = true

        let tellings: [(IslandID, [(String, String)])] = [
            (.harbour, [
                ("What could you see from the window of the house you grew up in?",
                 "From my bedroom window in Splott I could see the steelworks glowing orange at night. Mam said it was the dragon breathing. I used to wave to it before bed."),
                ("What did the kitchen smell like when you were small?",
                 "Bara brith on a Saturday and coal from the range. Mam's kitchen always smelled of Sunlight soap too."),
                ("Who lived next door, and what were they like?",
                 "Mrs Pugh next door had a canary called Joey. She passed us toffee through the gap in the fence."),
                ("What sounds did your street make in the morning?",
                 "The milkman's horse clopping down Railway Street, and the hooter from the steelworks calling the men in."),
                ("What was bath night like in your house?",
                 "Friday was bath night, the tin bath in front of the fire. I was the youngest so I went in last, and the water was nearly cold!")
            ]),
            (.rockpools, [
                ("What games did you play outside when you were small?",
                 "Hopscotch and skipping in the lane. We played kick the can until Mam shouted us in for tea."),
                ("Where was your favourite hiding place?",
                 "Under the stairs with my brother Gareth. We kept a torch and a tin of sherbet lemons in there."),
                ("What sweets did you spend your pennies on?",
                 "Sherbet lemons and pear drops from Mr Evans' shop on the corner. A ha'penny went a long way then."),
                ("Who was your partner in mischief?",
                 "Gareth, always Gareth. We once let Joey the canary out by mistake and spent all afternoon catching him."),
                ("What did the park or the beach look like on a summer's day?",
                 "Barry Island on the Sunday school trip. We paddled at Whitmore Bay and I lost my sandal to a wave.")
            ]),
            (.pier, [
                ("Where did you go with your friends on a Saturday night?",
                 "The Top Rank in town. My friend Mair and I made our own skirts and we'd dance till the last bus."),
                ("What music made you want to get up and dance?",
                 "\"Blue Moon\" always got me up. And anything by Shirley Bassey, she was one of ours from Tiger Bay."),
                ("What did you wear when you went somewhere special?",
                 "A blue dress with white polka dots that I saved three months for. I felt like a film star in it."),
                ("Tell me about the first time someone caught your eye.",
                 "Dai, at the Top Rank. He trod on my foot twice and then asked if he could walk me home."),
                ("What was the best film you saw at the pictures?",
                 "We saw Roman Holiday at the Odeon on Queen Street. I cried all the way home on the bus.")
            ]),
            (.hearthCove, [
                ("How did you meet someone who mattered to you?",
                 "Dai walked me home from the Top Rank and asked me to the Odeon the next week. We were married at Bethel chapel."),
                ("What did your first home together look like?",
                 "Two rooms above a butcher's in Canton. Dai painted the kitchen yellow because I said it was a happy colour."),
                ("What was a Sunday like in your house?",
                 "Chapel in the morning, then roast lamb with the whole family round the table. Dai always carved."),
                ("What song makes you think of someone you love?",
                 "\"Calon Lân\". Dai sang it in the bath every Sunday, very loud and not very well."),
                ("What made your children laugh?",
                 "Our Sian laughed at Dai pretending to be a seagull on the beach at Porthcawl. She still does it now.")
            ]),
            (.shipyard, [
                ("Tell me about your first job. Who worked alongside you?",
                 "I packed flour at Spillers mill by the docks. Mair worked next to me on the line and we sang all day."),
                ("What did your hands do all day at work?",
                 "Folding and stacking the bags, white with flour up to my elbows. You'd be sneezing flour for hours."),
                ("What was the first thing you bought with your wages?",
                 "A wireless for Mam. She listened to it every evening with her feet up by the range.")
            ]),
            (.sunlitBay, [
                ("Is there a smell that always makes you smile?",
                 "Welsh cakes on the bakestone. I can smell them now. My Nan made them every Saturday."),
                ("Tell me about an animal you loved.",
                 "Our dog Bob, a little black terrier. He followed Dai to the pub and waited outside every night.")
            ]),
            (.farShore, [
                ("Tell me about a journey you'll never forget.",
                 "We went to Tenby in Dai's brother's car the summer Sian was born. It broke down twice and we sang all the way.")
            ])
        ]

        var day = Calendar.current.date(byAdding: .day, value: -46, to: Date()) ?? Date()
        for (island, items) in tellings {
            for (question, answer) in items {
                var story = Story(island: island, date: day)
                story.exchanges = [Exchange(question: question, answer: answer,
                                            reflection: Understanding.reflection(of: answer, language: .english), date: day)]
                j.stories.append(story)
                let names: Set<String> = ["glenys", "glenys morgan"]
                for c in KeepsakeFinder.find(in: answer, language: .english, skipping: names) {
                    _ = j.addKeepsake(name: c.name, kind: c.kind, sentence: c.sentence, island: island, storyID: story.id)
                }
                day = day.addingTimeInterval(36 * 3600)
            }
        }

        // A follow-up, so one story shows how a tide goes deeper.
        if let i = j.stories.firstIndex(where: { $0.opening.hasPrefix("What was bath night") }) {
            j.stories[i].exchanges.append(Exchange(question: "Who filled the tin bath?",
                                                   answer: "Dad carried the water from the boiler, a kettle at a time. Mam put a towel on the fireguard to warm."))
        }

        j.bottles = [Bottle(from: "Sian", question: language.pick("Mam, what was your wedding day like?", "Mam, sut ddiwrnod oedd diwrnod eich priodas?"),
                            island: .hearthCove, sent: Date().addingTimeInterval(-3600 * 5))]
        return j
    }
}

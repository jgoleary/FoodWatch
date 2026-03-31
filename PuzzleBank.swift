struct Puzzle {
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

struct PuzzleBank {
    static let all: [Puzzle] = [

        // MARK: Vocabulary

        Puzzle(
            question: "What does 'ephemeral' mean?",
            options: ["Lasting forever", "Lasting a very short time", "Deeply meaningful", "Physically heavy"],
            correctIndex: 1,
            explanation: "Ephemeral means lasting for a very short time — much like a craving."
        ),
        Puzzle(
            question: "What does 'sanguine' mean?",
            options: ["Pessimistic", "Indifferent", "Optimistic", "Exhausted"],
            correctIndex: 2,
            explanation: "Sanguine means optimistic, especially in a difficult situation."
        ),
        Puzzle(
            question: "What does 'laconic' mean?",
            options: ["Using many words", "Using very few words", "Overly emotional", "Physically strong"],
            correctIndex: 1,
            explanation: "Laconic means using very few words — brief and to the point."
        ),
        Puzzle(
            question: "What does 'torpor' mean?",
            options: ["High energy", "Mental clarity", "Sluggish inactivity", "Sharp hunger"],
            correctIndex: 2,
            explanation: "Torpor is a state of sluggishness — often how late eating makes you feel the next morning."
        ),
        Puzzle(
            question: "What does 'stolid' mean?",
            options: ["Emotionally expressive", "Calm and not easily moved", "Physically solid", "Highly intelligent"],
            correctIndex: 1,
            explanation: "Stolid means calm, dependable, and not easily excited or upset."
        ),

        // MARK: Analogies

        Puzzle(
            question: "Composer is to symphony as architect is to ___",
            options: ["Brick", "Blueprint", "Building", "Hammer"],
            correctIndex: 2,
            explanation: "A composer creates a symphony; an architect creates a building."
        ),
        Puzzle(
            question: "Parched is to water as famished is to ___",
            options: ["Sleep", "Food", "Exercise", "Music"],
            correctIndex: 1,
            explanation: "Parched means desperately thirsty; famished means desperately hungry."
        ),
        Puzzle(
            question: "Novel is to chapter as album is to ___",
            options: ["Artist", "Melody", "Track", "Concert"],
            correctIndex: 2,
            explanation: "A novel is divided into chapters; an album is divided into tracks."
        ),
        Puzzle(
            question: "Rudder is to ship as ___ is to bicycle",
            options: ["Pedal", "Wheel", "Handlebar", "Chain"],
            correctIndex: 2,
            explanation: "A rudder steers a ship; handlebars steer a bicycle."
        ),
        Puzzle(
            question: "Prologue is to epilogue as introduction is to ___",
            options: ["Chapter", "Paragraph", "Conclusion", "Index"],
            correctIndex: 2,
            explanation: "A prologue comes before a story; an epilogue after. An introduction comes before an argument; a conclusion after."
        ),

        // MARK: Odd one out

        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Sonnet", "Haiku", "Novel", "Limerick"],
            correctIndex: 2,
            explanation: "Sonnet, haiku, and limerick are all poetic forms. A novel is prose fiction."
        ),
        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Oboe", "Clarinet", "Violin", "Bassoon"],
            correctIndex: 2,
            explanation: "Oboe, clarinet, and bassoon are woodwind instruments. Violin is a string instrument."
        ),
        Puzzle(
            question: "Which word doesn't belong?",
            options: ["Brooding", "Pensive", "Contemplative", "Impulsive"],
            correctIndex: 3,
            explanation: "Brooding, pensive, and contemplative all describe deep, reflective thought. Impulsive means acting without reflection."
        )
    ]
}

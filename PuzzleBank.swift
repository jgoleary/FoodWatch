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

        // MARK: History trivia

        Puzzle(
            question: "Which country was the first to grant women the right to vote?",
            options: ["Australia", "New Zealand", "Norway", "Finland"],
            correctIndex: 1,
            explanation: "New Zealand became the first self-governing country to grant women the vote in 1893."
        ),
        Puzzle(
            question: "In what year did the Berlin Wall fall?",
            options: ["1987", "1989", "1991", "1993"],
            correctIndex: 1,
            explanation: "The Berlin Wall fell on November 9, 1989, marking the end of the Cold War era."
        ),
        Puzzle(
            question: "Which civilization built Machu Picchu?",
            options: ["Aztec", "Maya", "Inca", "Olmec"],
            correctIndex: 2,
            explanation: "The Inca built Machu Picchu in the 15th century high in the Andes Mountains of Peru."
        ),
        Puzzle(
            question: "The French Revolution began in what year?",
            options: ["1776", "1789", "1799", "1804"],
            correctIndex: 1,
            explanation: "The French Revolution began in 1789 with the storming of the Bastille on July 14."
        ),
        Puzzle(
            question: "Who was the first person to circumnavigate the globe?",
            options: ["Christopher Columbus", "Vasco da Gama", "Ferdinand Magellan", "Francis Drake"],
            correctIndex: 2,
            explanation: "Magellan's expedition (1519–1522) was the first to circumnavigate the globe, though Magellan himself died en route."
        ),

        // MARK: Geography trivia

        Puzzle(
            question: "What is the smallest country in the world by area?",
            options: ["Monaco", "Liechtenstein", "Vatican City", "San Marino"],
            correctIndex: 2,
            explanation: "Vatican City covers just 0.44 km², making it the world's smallest independent state."
        ),
        Puzzle(
            question: "Which country contains the most freshwater lakes?",
            options: ["Russia", "USA", "Canada", "Finland"],
            correctIndex: 2,
            explanation: "Canada holds about 60% of the world's freshwater lakes — over 2 million of them."
        ),
        Puzzle(
            question: "What is the capital of Australia?",
            options: ["Sydney", "Melbourne", "Canberra", "Brisbane"],
            correctIndex: 2,
            explanation: "Canberra has been Australia's capital since 1913, chosen as a compromise between Sydney and Melbourne."
        ),
        Puzzle(
            question: "Which desert is the largest in the world?",
            options: ["Sahara", "Gobi", "Antarctic", "Arabian"],
            correctIndex: 2,
            explanation: "Antarctica is technically the world's largest desert — a cold desert with less than 200mm of precipitation per year."
        ),
        Puzzle(
            question: "The Amazon River flows into which ocean?",
            options: ["Pacific", "Atlantic", "Caribbean Sea", "Gulf of Mexico"],
            correctIndex: 1,
            explanation: "The Amazon flows east across South America and empties into the Atlantic Ocean near Marajó Island."
        ),

        // MARK: Lateral thinking

        Puzzle(
            question: "The more you take, the more you leave behind. What am I?",
            options: ["Time", "Footsteps", "Memories", "Shadows"],
            correctIndex: 1,
            explanation: "Every step you take leaves a footstep behind."
        ),
        Puzzle(
            question: "I speak without a mouth, hear without ears, and come alive with wind. What am I?",
            options: ["A ghost", "An echo", "A dream", "A river"],
            correctIndex: 1,
            explanation: "An echo reflects sound back — no mouth, no ears, amplified by moving air."
        ),
        Puzzle(
            question: "You see me once in June, twice in November, never in May. What am I?",
            options: ["Rain", "The letter E", "A full moon", "Daylight saving"],
            correctIndex: 1,
            explanation: "Count the E's: J-u-n-e (one), N-o-v-e-m-b-e-r (two), M-a-y (none)."
        ),
        Puzzle(
            question: "What has keys but no locks, space but no room, and lets you enter but not walk in?",
            options: ["A map", "A keyboard", "A dictionary", "A safe"],
            correctIndex: 1,
            explanation: "A keyboard has keys, a space bar, and an Enter key — but no physical room to enter."
        ),
        Puzzle(
            question: "What gets wetter the more it dries?",
            options: ["A sponge", "A towel", "A raincoat", "Ice"],
            correctIndex: 1,
            explanation: "A towel absorbs water as it dries things — so it gets wetter the more it dries."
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

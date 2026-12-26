import Foundation

enum Exercise: String, Identifiable, CaseIterable {
    case breathe, urge, ground, halt, muscles, mindful, reframe, activity, gratitude, plan, kind, letter
    var id: String { rawValue }

    enum Group: String, CaseIterable {
        case immediate = "In the moment"
        case reflection = "Reflection and planning"

        var practices: [Exercise] {
            switch self {
            case .immediate: [.breathe, .urge, .ground, .halt, .muscles, .mindful]
            case .reflection: [.reframe, .activity, .gratitude, .plan, .kind, .letter]
            }
        }
    }

    struct Guide {
        let title: String
        let icon: String
        let intro: String
        let reference: String
        var prompts: [String] = []
    }
    var guide: Guide {
        switch self {
        case .breathe:
            Guide(
                title: "Guided breathing", icon: "wind",
                intro:
                    "Find a comfortable pace. Breathe gently without forcing it. Stop if you feel dizzy or uncomfortable.",
                reference:
                    "https://www.nhs.uk/mental-health/self-help/guides-tools-and-activities/breathing-exercises-for-stress/",
                prompts: [])
        case .urge:
            Guide(
                title: "Urge surfing", icon: "water.waves",
                intro: "Observe an urge without needing it to go away.",
                reference: "https://www.mirecc.va.gov/MIRECC/visn5/EBT/CBT-SUD/Urge-Surfing.asp",
                prompts: [
                    "Notice where the urge shows up in your body.",
                    "Explore its shape, warmth or tension for a few breaths.",
                    "Notice any changes, even if the urge feels the same or stronger.",
                ])
        case .ground:
            Guide(
                title: "Sensory grounding", icon: "hand.raised.fill",
                intro: "Explore the present with your senses. Adapt or skip any sense.",
                reference:
                    "https://www.nhsinform.scot/healthy-living/mental-wellbeing/breathing-and-relaxation-exercises/grounding-exercises",
                prompts: [
                    "Find five things you can see.", "Notice four textures you can feel.",
                    "Listen for three sounds.", "Notice two scents.", "Notice one taste.",
                ])
        case .halt:
            Guide(
                title: "HALT", icon: "heart.text.square",
                intro: "Check for needs that might deserve attention. Choose any that fit.",
                reference: "https://www.va.gov/WHOLEHEALTHLIBRARY/docs/Reducing-Relapse-Risk.pdf",
                prompts: [])
        case .muscles:
            Guide(
                title: "Muscle relaxation", icon: "figure.cooldown",
                intro: "Tense lightly for a moment, then release. Breathe normally. Skip painful or injured areas.",
                reference:
                    "https://www.nhsinform.scot/healthy-living/mental-wellbeing/breathing-and-relaxation-exercises/progressive-muscle-relaxation",
                prompts: [
                    "Curl your fingers gently, then open your hands.",
                    "Lift your shoulders a little. Let them settle.",
                    "Gently raise your eyebrows. Let your face soften.",
                    "Curl your toes lightly, then relax your feet.",
                ])
        case .mindful:
            Guide(
                title: "Mindfulness", icon: "sun.horizon",
                intro: "Spend a few moments noticing without judging.",
                reference: "https://www.va.gov/WHOLEHEALTHLIBRARY/tools/substance-use.asp",
                prompts: [
                    "Let your eyes rest on a familiar object.",
                    "Notice a shape, a color or a sound for a few breaths.",
                    "If your mind wandered, gently return. Look around when ready.",
                ])
        case .reframe:
            Guide(
                title: "Cognitive reframing", icon: "bubble.left.and.text.bubble.right",
                intro: "Explore another way to understand a thought.",
                reference:
                    "https://www.nhs.uk/every-mind-matters/mental-wellbeing-tips/self-help-cbt-techniques/reframing-unhelpful-thoughts/",
                prompts: [
                    "What happened? What thought showed up?",
                    "What supports this thought? What points another way?",
                    "What would be a fairer way to describe this?",
                ])
        case .activity:
            Guide(
                title: "Behavioral activation", icon: "sun.max.fill",
                intro: "Choose a small, realistic activity you value.",
                reference:
                    "https://www.nhs.uk/every-mind-matters/mental-wellbeing-tips/self-help-cbt-techniques/tackling-your-to-do-list/",
                prompts: ["What could you try for a few minutes?", "When and where could you start?"])
        case .gratitude:
            Guide(
                title: "Gratitude", icon: "sparkles",
                intro: "Make room for something pleasant if it feels right. It’s fine to pass.",
                reference: "https://www.veteranshealthlibrary.va.gov/healthyliving/Stress/Mindfulness/145%2C894_VA",
                prompts: ["A moment I appreciated"])
        case .plan:
            Guide(
                title: "Coping plans", icon: "list.bullet.clipboard",
                intro: "Pair a situation with a response. Save it to My Plan.",
                reference: "https://pubmed.ncbi.nlm.nih.gov/17295981/",
                prompts: ["When this happens", "I can try"])
        case .kind:
            Guide(
                title: "Self-compassion", icon: "heart.fill",
                intro: "Try offering the kindness you might give a friend.",
                reference:
                    "https://www.cci.health.wa.gov.au/~/media/CCI/Consumer%20Modules/Building%20Self-Compassion/Building%20Self-Compassion%20-%2005%20-%20Self-Compassionate%20Thinking.pdf",
                prompts: ["What has been hard lately?", "What would you say to someone you care about?"])
        case .letter:
            Guide(
                title: "Future-self letters", icon: "envelope.fill",
                intro: "Write to yourself about what matters. Revisit your letter in practice history.",
                reference: "https://pubmed.ncbi.nlm.nih.gov/33595208/",
                prompts: ["Dear future me…"])
        }
    }
}

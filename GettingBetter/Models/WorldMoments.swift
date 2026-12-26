/// Gregorian calendar dates as reported by the sources in Docs/WORLD_MOMENTS.md.
struct WorldMoment: Sendable {
    let year: Int
    let month: Int
    let day: Int
    let title: String

    static let all: [WorldMoment] = [
        .init(year: 2019, month: 4, day: 10,
              title: "Astronomers shared the first image of a black hole."),
        .init(year: 2021, month: 4, day: 19,
              title: "The little helicopter Ingenuity took its first flight on Mars."),
        .init(year: 2022, month: 12, day: 19,
              title: "Countries agreed on a plan to protect biodiversity."),
        .init(year: 2023, month: 8, day: 23,
              title: "India’s Chandrayaan-3 landed on the Moon."),
        .init(year: 2024, month: 6, day: 20,
              title: "Conservationists reported a comeback for the Iberian lynx."),
        .init(year: 2025, month: 5, day: 20,
              title: "Heart Lamp won the International Booker Prize."),
        .init(year: 2025, month: 6, day: 23,
              title: "The Rubin Observatory in Chile shared its first images."),
        .init(year: 2025, month: 10, day: 10,
              title: "Conservationists reported a global rebound in green sea turtles."),
        .init(year: 2026, month: 1, day: 17,
              title: "A treaty to protect life on the high seas took effect."),
        .init(year: 2026, month: 2, day: 14,
              title: "New Zealand’s first kākāpō chick in four years hatched."),
        .init(year: 2026, month: 4, day: 10,
              title: "Four astronauts came home after flying around the Moon."),
        .init(year: 2026, month: 6, day: 5,
              title: "UNESCO named all of Aruba a biosphere reserve."),
        .init(year: 2026, month: 8, day: 12,
              title: "A total solar eclipse crossed Iceland and Spain."),
        .init(year: 2026, month: 9, day: 17,
              title: "The Euclid telescope caught a new comet on camera."),
        .init(year: 2026, month: 10, day: 31,
              title: "Senegal opened Africa’s first Youth Olympic Games."),
        .init(year: 2026, month: 12, day: 2,
              title: "UNESCO recognized Tanzania’s singeli music as cultural heritage."),
    ]
}

import FightRules
import Foundation
import TurnkeeperKit

/// The influence dinner as the App Store's pictures show it: four guests, each with a Community Use picture from the
/// Paizo Blog (`DemoStoreArt`). The guests' details are the demo's own.
extension DemoSubsystems {
    static func storeInfluencePlan() -> SubsystemPlan {
        var plan = SubsystemPlan.starting(.influence)
        plan.roundLimit = 4
        plan.roundLength = "20 minutes"
        plan.targets = [
            npc("Blunderbuss", text: "A gunsmith who trusts his own aim more than anyone's word.",
                statistics: "Perception +13, Will +11", discovery: "DC 17 Perception, DC 15 Crafting",
                influence: "DC 18 Crafting, DC 20 Diplomacy, DC 16 Intimidation",
                thresholds: [(2, "He shows them the ledger."), (5, "He names his buyer.")],
                facts: [(.weakness, "A well-made weapon"), (.resistance, "Flattery")]),
            npc("Vali Cairne", text: "A sharp-eyed agent who keeps her lodge's secrets close.",
                statistics: "Perception +14, Will +13", discovery: "DC 18 Society, DC 16 Perception",
                influence: "DC 19 Diplomacy, DC 17 Society, DC 21 Deception",
                thresholds: [(3, "She shares the lodge's map."), (6, "She vouches for them.")],
                facts: [(.weakness, "Honesty"), (.bias, "Distrusts nobles")]),
            npc("Csilla Freed", text: "Newly free, and wary of anyone who asks too many questions.",
                statistics: "Perception +11, Will +12", discovery: "DC 15 Perception, DC 17 Society",
                influence: "DC 16 Diplomacy, DC 18 Performance",
                thresholds: [(2, "She tells them where she was held.")],
                facts: [(.resistance, "Raised voices")]),
            npc("J. Dacilane", text: "A young scholar with a pocket watch and an answer for everything.",
                statistics: "Perception +12, Will +15", discovery: "DC 18 Occultism, DC 16 Perception",
                influence: "DC 17 Occultism, DC 19 Diplomacy, DC 21 Deception",
                thresholds: [(3, "He reads the watch's runes."), (6, "He joins them.")],
                facts: [(.weakness, "A good puzzle"), (.resistance, "Threats")])
        ]
        return plan
    }
}

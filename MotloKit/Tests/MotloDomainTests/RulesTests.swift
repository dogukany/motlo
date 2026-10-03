import MotloDomain
import Testing

struct RulesTests {
    @Test func freePlanAddsOnlyTheFirstVehicle() {
        #expect(FreePlan.canAddVehicle(toExisting: 0, isPro: false))
        #expect(!FreePlan.canAddVehicle(toExisting: 1, isPro: false))
        #expect(FreePlan.canAddVehicle(toExisting: 5, isPro: true))
    }

    @Test func withoutProOnlyTheOldestVehicleStaysEditable() {
        #expect(!FreePlan.isLocked(position: 0, isPro: false))
        #expect(FreePlan.isLocked(position: 1, isPro: false))
        #expect(FreePlan.isLocked(position: 3, isPro: false))
        #expect(!FreePlan.isLocked(position: 3, isPro: true))
    }

    @Test func onlyProSyncs() {
        #expect(SyncPolicy.isCloudEnabled(isPro: true))
        #expect(!SyncPolicy.isCloudEnabled(isPro: false))
    }

    @Test func odometerOnlyMovesForward() {
        #expect(Odometer.raised(current: nil, by: nil) == nil)
        #expect(Odometer.raised(current: nil, by: 48_213) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: 48_500) == 48_500)
        #expect(Odometer.raised(current: 48_213, by: 47_900) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: nil) == 48_213)
        #expect(Odometer.raised(current: 48_213, by: 0) == 48_213)
    }

    @Test func textIsTrimmedAndEmptyBecomesNil() {
        #expect("  34 ABC 123 \n".trimmed == "34 ABC 123")
        #expect("   ".nonEmpty == nil)
        #expect(" Beyaz ".nonEmpty == "Beyaz")
    }
}

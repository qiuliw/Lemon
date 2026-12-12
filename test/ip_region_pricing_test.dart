import 'package:fl_clash/xboard/domain/models/plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const plan = DomainPlan(
    id: 1,
    name: 'Dedicated IP',
    groupId: 1,
    transferQuota: 0,
    monthlyPrice: 48,
    quarterlyPrice: 120,
    ipCountries: {'JP': 'Japan', 'HK': 'Hong Kong'},
    ipCountryPrices: {
      'JP': {'month_price': 60.50},
      'HK': {'month_price': 52},
    },
  );

  test('selecting a region applies its fixed price for the chosen period', () {
    expect(plan.getPriceByPeriod(PlanPeriod.monthly, country: 'JP'), 60.50);
    expect(plan.getPriceByPeriod(PlanPeriod.monthly, country: 'HK'), 52);
    expect(plan.getPriceByPeriod(PlanPeriod.quarterly, country: 'JP'), 120);
    expect(plan.getPriceByPeriod(PlanPeriod.yearly, country: 'JP'), isNull);
  });

  test('the starting price is available in a selectable region', () {
    expect(plan.lowestPrice, 52);
    expect(plan.copyWith(ipCountryPrices: const {}).lowestPrice, 48);
  });
}

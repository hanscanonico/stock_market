import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    band: { upper: 100, lower: -100 },
    yTickValues: [-200, -100, 0, 100, 200]
  }
}

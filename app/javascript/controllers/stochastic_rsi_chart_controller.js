import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    band: { upper: 80, lower: 20 },
    yMin: 0,
    yMax: 100,
    yTickValues: [0, 20, 50, 80, 100]
  }
}

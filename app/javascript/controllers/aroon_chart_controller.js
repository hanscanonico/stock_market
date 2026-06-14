import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    band: { upper: 75, lower: 25 },
    yMin: 0,
    yMax: 100,
    yTickValues: [0, 25, 50, 75, 100]
  }
}

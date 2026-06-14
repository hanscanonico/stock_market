import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    band: { upper: 70, lower: 30 },
    yMin: 0,
    yMax: 100,
    yTickValues: [0, 30, 50, 70, 100]
  }
}

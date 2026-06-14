import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    band: { upper: -20, lower: -80 },
    yMin: -100,
    yMax: 0,
    yTickValues: [-100, -80, -50, -20, 0]
  }
}

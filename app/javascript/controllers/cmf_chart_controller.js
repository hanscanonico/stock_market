import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = {
    zeroLine: true,
    yMin: -1,
    yMax: 1,
    yTickValues: [-1, -0.5, 0, 0.5, 1]
  }
}

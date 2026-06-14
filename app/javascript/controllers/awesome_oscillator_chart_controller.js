import PanedIndicatorChartController from "controllers/paned_indicator_chart_controller"

export default class extends PanedIndicatorChartController {
  static chartConfig = { type: "bar", zeroLine: true }
}

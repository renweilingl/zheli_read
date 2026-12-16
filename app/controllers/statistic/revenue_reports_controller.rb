class Statistic::RevenueReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      items = @resource.group("DATE(created_at)").select(
        "DATE(created_at) as record_date",
        "COUNT(*) as order_count",
        "SUM(CASE WHEN status = 1 THEN amount ELSE 0 END) as revenue",
        "SUM(CASE WHEN status = 1 THEN 1 ELSE 0 END) as paid_count",
        "SUM(CASE WHEN status = 3 THEN 1 ELSE 0 END) as refund_count",
        "AVG(CASE WHEN status = 1 THEN amount ELSE NULL END) as avg_order_amount"
      ).order("record_date desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
        {
          record_date: r.record_date,
          order_count: r.order_count,
          revenue: r.revenue.to_f.round(2),
          paid_count: r.paid_count,
          refund_count: r.refund_count,
          avg_order_amount: r.avg_order_amount ? r.avg_order_amount.to_f.round(2) : 0
        }
      }
      render json: {data: items, code: 0, count: @resource.group("DATE(created_at)").count}
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "收入统计.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "收入统计"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[日期 订单数 收入金额 已支付订单 已退款订单 客单价]

    idx = 1
    @resource.group("DATE(created_at)").select(
      "DATE(created_at) as record_date",
      "COUNT(*) as order_count",
      "SUM(CASE WHEN status = 1 THEN amount ELSE 0 END) as revenue",
      "SUM(CASE WHEN status = 1 THEN 1 ELSE 0 END) as paid_count",
      "SUM(CASE WHEN status = 3 THEN 1 ELSE 0 END) as refund_count",
      "AVG(CASE WHEN status = 1 THEN amount ELSE NULL END) as avg_order_amount"
    ).order("record_date desc").each do |r|
      sheet1.row(idx).concat [r.record_date, r.order_count, r.revenue.to_f.round(2), r.paid_count, r.refund_count, r.avg_order_amount ? r.avg_order_amount.to_f.round(2) : 0]
      idx += 1
    end

    book.write xls_report
    xls_report.string
  end

  def get_data
    @start_date = Time.now.to_date - 30.days
    @end_date = Time.now.to_date

    if params[:start_date].present?
      @start_date = Date.parse(params[:start_date])
    end
    if params[:end_date].present?
      @end_date = Date.parse(params[:end_date])
    end

    @resource = Order.where("DATE(created_at) BETWEEN ? AND ?", @start_date, @end_date)
  end
end

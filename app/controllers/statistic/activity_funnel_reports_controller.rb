class Statistic::ActivityFunnelReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  EVENT_TYPES = %w[h5_enter banner_click bottom_bar_click order_submit payment_success].freeze
  EVENT_LABELS = {
    'h5_enter' => '进入页面',
    'banner_click' => '点击Banner',
    'bottom_bar_click' => '点击底部',
    'order_submit' => '提交订单',
    'payment_success' => '支付成功'
  }.freeze

  def index
    if request.xhr?
      items = @resource.group("stat_date", "activity_id").select(
        "stat_date",
        "activity_id",
        "SUM(CASE WHEN event_type IN ('活动页显示') THEN 1 ELSE 0 END) as h5_enter",
        "SUM(CASE WHEN event_type IN ('banner', '我的 banner') THEN 1 ELSE 0 END) as banner_click",
        "SUM(CASE WHEN event_type IN ('底部') THEN 1 ELSE 0 END) as bottom_bar_click",
        "SUM(CASE WHEN event_type IN ('点击下单') THEN 1 ELSE 0 END) as order_submit",
        "SUM(CASE WHEN event_type IN ('下单成功') THEN 1 ELSE 0 END) as payment_success"
      ).order("stat_date desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
        h5 = r.h5_enter.to_i
        banner = r.banner_click.to_i
        bottom = r.bottom_bar_click.to_i
        order = r.order_submit.to_i
        pay = r.payment_success.to_i
        {
          record_date: r.stat_date,
          activity_id: r.activity_id,
          activity_name: @activity_names[r.activity_id] || "活动#{r.activity_id}",
          h5_enter: h5,
          banner_click: banner,
          bottom_bar_click: bottom,
          order_submit: order,
          payment_success: pay,
          enter_to_order: h5 > 0 ? "#{(order.to_f / h5 * 100).round(1)}%" : "-",
          order_to_pay: order > 0 ? "#{(pay.to_f / order * 100).round(1)}%" : "-"
        }
      }
      render json: {data: items, code: 0, count: @resource.group("stat_date", "activity_id").count}
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "活动转化漏斗.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "活动转化漏斗"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[日期 活动ID 活动名称 进入页面 点击Banner 点击底部 提交订单 支付成功 进入→下单 下单→支付]

    idx = 1
    @resource.group("stat_date", "activity_id").select(
      "stat_date",
      "activity_id",
      "SUM(CASE WHEN event_type IN ('活动页显示') THEN 1 ELSE 0 END) as h5_enter",
      "SUM(CASE WHEN event_type IN ('banner', '我的 banner') THEN 1 ELSE 0 END) as banner_click",
      "SUM(CASE WHEN event_type IN ('底部') THEN 1 ELSE 0 END) as bottom_bar_click",
      "SUM(CASE WHEN event_type IN ('点击下单') THEN 1 ELSE 0 END) as order_submit",
      "SUM(CASE WHEN event_type IN ('下单成功') THEN 1 ELSE 0 END) as payment_success"
    ).order("stat_date desc").each do |r|
      h5 = r.h5_enter.to_i
      order = r.order_submit.to_i
      pay = r.payment_success.to_i
      sheet1.row(idx).concat [
        r.stat_date, r.activity_id, @activity_names[r.activity_id] || "活动#{r.activity_id}",
        r.h5_enter, r.banner_click, r.bottom_bar_click, r.order_submit, r.payment_success,
        h5 > 0 ? "#{(order.to_f / h5 * 100).round(1)}%" : "-",
        order > 0 ? "#{(pay.to_f / order * 100).round(1)}%" : "-"
      ]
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

    @resource = ActivityClickEvent.where(stat_date: @start_date.to_s..@end_date.to_s)
    @activity_names = Activity.all.each_with_object({}) { |a, h| h[a.id] = a.content }
  end
end

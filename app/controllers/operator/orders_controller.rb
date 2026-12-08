class Operator::OrdersController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    authorize Order

    @per_page = params[:per_page] || 20

    @orders = @orders.paginate(page: params[:page], per_page: @per_page).order("id desc")
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for(@orders.order("id asc")),
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "订单数据.xls")
      end
      format.html
    end
  end

  # 订单退款：不调用真实退款渠道，只记录退款状态并把订单置为已退款
  def refund
    authorize Order

    @order = Order.find_by(id: params[:id])
    if @order.nil?
      return render json: { success: false, errors: ["订单不存在"] }, status: :not_found
    end

    unless @order.paid?
      return render json: { success: false, errors: ["只有已支付的订单才能退款"] }, status: :unprocessable_entity
    end

    amount_str = params[:refund_amount].to_s.strip
    days_str = params[:deduct_days].to_s.strip
    amount = amount_str.match?(/\A\d+(\.\d{1,2})?\z/) ? BigDecimal(amount_str) : nil
    days = days_str.match?(/\A\d+\z/) ? days_str.to_i : nil

    errors = []
    errors << "请输入正确的退款金额（最多两位小数）" if amount.nil?
    errors << "退款金额必须大于 0" if amount && amount <= 0
    errors << "退款金额不能大于订单金额 #{@order.amount.round(2)} 元" if amount && amount > @order.amount
    errors << "请输入正确的减扣天数（正整数）" if days.nil?
    errors << "减扣天数必须大于 0" if days && days <= 0

    if errors.any?
      return render json: { success: false, errors: errors }, status: :unprocessable_entity
    end

    #if @order.update(status: :refunded, refund_state: true, refund_user: current_user&.name, refund_at: Time.current)
    if @order.update(refund_state: true, refund_user: current_user&.name, refund_at: Time.current, refund_amount: amount)
      if Rails.env.production?
        begin
          url = "https://api.zheliyuedu.cn/api/memberships/refund"
          data = {uuid: @order.app_user.uuid, order_no: @order.order_no, refund_amount: amount, deduct_days: days}
          res = HTTParty.post(url, body: data.to_json, headers: {'Content-Type' => 'application/json'})

          Rails.logger.info("[Order] ##{@order.order_no} refund by #{current_user&.name}, amount=#{amount}, deduct_days=#{days}, status=#{res.code}, body=#{res.body.to_s.force_encoding('UTF-8')}")
          render json: { success: true, message: "退款成功" }
        rescue => e
          Rails.logger.error("[Order] ##{@order.order_no} refund API error: #{e.message}")
          render json: { success: true, message: "退款已记录，但通知支付系统失败，请稍后确认" }
        end
      else
        render json: { success: true, message: "退款成功" }
      end
    else
      render json: { success: false, errors: @order.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private
  def xls_content_for(items)
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "订单数据"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    head_array = %w[订单号 用户ID 渠道 金额 支付方式 支付时间 订单状态]
    sheet1.row(0).concat head_array

    idx = 1
    items.each do |r|
      data = [r.order_no, r.app_user_id, r.channel, r.amount.round(2), r.payment_method, r.created_at.strftime('%Y-%m-%d %H:%M:%S'), r.hum_status]
      sheet1.row(idx).concat data
      idx += 1
    end

    book.write xls_report
    xls_report.string
  end

  def get_data
    cond = params[:q] || {}

    @start_date = Time.now.to_date - 1.year
    @end_date = Time.now.to_date
    if params[:start_date].present?
      @start_date = params[:start_date]
    end

    if params[:end_date].present?
      @end_date = params[:end_date]
    end
    cond[:created_at_gteq] = @start_date
    # 日期选择器只给到天，lteq 会被当成当天 00:00:00，导致 end_date 当天的数据查不到
    cond[:created_at_lteq] = "#{@end_date} 23:59:59"

    @q = Order.includes(:app_user, :package).where.not(status: :pending).ransack(cond)
    @orders = @q.result
  end
end

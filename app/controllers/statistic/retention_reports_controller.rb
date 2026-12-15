class Statistic::RetentionReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      items = @retention_data.paginate(page: params[:page], per_page: params[:limit]).map { |r|
        reg = r["registered"]
        r1 = r["day1_retained"]
        r7 = r["day7_retained"]
        r30 = r["day30_retained"]
        {
          record_date: r["reg_date"],
          registered: reg,
          day1_retained: r1,
          day1_rate: reg > 0 ? "#{(r1.to_f / reg * 100).round(1)}%" : "-",
          day7_retained: r7,
          day7_rate: reg > 0 ? "#{(r7.to_f / reg * 100).round(1)}%" : "-",
          day30_retained: r30,
          day30_rate: reg > 0 ? "#{(r30.to_f / reg * 100).round(1)}%" : "-"
        }
      }
      render json: {data: items, code: 0, count: @retention_data.size}
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "用户留存统计.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "用户留存统计"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[日期 注册人数 次日留存数 次日留存率 7日留存数 7日留存率 30日留存数 30日留存率]

    idx = 1
    @retention_data.each do |r|
      reg = r["registered"]
      r1 = r["day1_retained"]
      r7 = r["day7_retained"]
      r30 = r["day30_retained"]
      sheet1.row(idx).concat [
        r["reg_date"], reg, r1, reg > 0 ? "#{(r1.to_f / reg * 100).round(1)}%" : "-",
        r7, reg > 0 ? "#{(r7.to_f / reg * 100).round(1)}%" : "-",
        r30, reg > 0 ? "#{(r30.to_f / reg * 100).round(1)}%" : "-"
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
      @start_date = params[:start_date]
    end
    if params[:end_date].present?
      @end_date = params[:end_date]
    end

    # 获取日期范围内每天的注册用户及其留存情况
    user_ids_by_date = AppUser.where("DATE(created_at) BETWEEN ? AND ?", @start_date, @end_date)
                              .group("DATE(created_at)")
                              .pluck("DATE(created_at)")

    # 预加载所有用户的阅读记录
    reading_dates = UserReadingDailyStats.where(stat_date: (@start_date - 30.days).to_s..(@end_date + 30.days).to_s)
                                         .pluck(:app_user_id, :stat_date)

    reading_by_user = reading_dates.each_with_object(Hash.new { |h, k| h[k] = Set.new }) do |(uid, date), hash|
      hash[uid] << Date.parse(date)
    end

    @retention_data = user_ids_by_date.map do |reg_date|
      reg_date_str = reg_date.to_s
      users = AppUser.where("DATE(created_at) = ?", reg_date).pluck(:id)
      reg_count = users.size

      day1 = users.count { |uid| reading_by_user[uid].include?(Date.parse(reg_date_str) + 1) }
      day7 = users.count { |uid| (1..7).any? { |d| reading_by_user[uid].include?(Date.parse(reg_date_str) + d) } }
      day30 = users.count { |uid| (1..30).any? { |d| reading_by_user[uid].include?(Date.parse(reg_date_str) + d) } }

      {
        "reg_date" => reg_date_str,
        "registered" => reg_count,
        "day1_retained" => day1,
        "day7_retained" => day7,
        "day30_retained" => day30
      }
    end.sort_by { |r| r["reg_date"] }.reverse
  end
end

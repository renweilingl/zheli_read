class Statistic::RetentionReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      page = (params[:page] || 1).to_i
      per_page = (params[:limit] || 30).to_i
      offset = (page - 1) * per_page
      items = @retention_data[offset, per_page].map { |r|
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
      } || []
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
    @start_date = 30.days.ago.to_date
    @end_date = Date.today

    if params[:start_date].present?
      @start_date = Date.parse(params[:start_date])
    end
    if params[:end_date].present?
      @end_date = Date.parse(params[:end_date])
    end

    # 获取每日注册用户数和留存数
    retention_sql = <<-SQL
      SELECT
        DATE(u.created_at) as reg_date,
        COUNT(DISTINCT u.id) as registered,
        COUNT(DISTINCT CASE WHEN DATEDIFF(s.stat_date, DATE(u.created_at)) = 1 THEN u.id END) as day1_retained,
        COUNT(DISTINCT CASE WHEN DATEDIFF(s.stat_date, DATE(u.created_at)) BETWEEN 1 AND 7 THEN u.id END) as day7_retained,
        COUNT(DISTINCT CASE WHEN DATEDIFF(s.stat_date, DATE(u.created_at)) BETWEEN 1 AND 30 THEN u.id END) as day30_retained
      FROM app_users u
      LEFT JOIN user_reading_daily_stats s ON s.app_user_id = u.id
        AND s.stat_date BETWEEN DATE_SUB(DATE(u.created_at), INTERVAL 1 DAY) AND DATE_ADD(DATE(u.created_at), INTERVAL 31 DAY)
      WHERE DATE(u.created_at) BETWEEN ? AND ?
      GROUP BY DATE(u.created_at)
      ORDER BY DATE(u.created_at) DESC
    SQL

    @retention_data = ActiveRecord::Base.connection.select_all(
      ActiveRecord::Base.sanitize_sql([retention_sql, @start_date, @end_date])
    ).map do |row|
      {
        "reg_date" => row["reg_date"].to_s,
        "registered" => row["registered"].to_i,
        "day1_retained" => row["day1_retained"].to_i,
        "day7_retained" => row["day7_retained"].to_i,
        "day30_retained" => row["day30_retained"].to_i
      }
    end
  end
end

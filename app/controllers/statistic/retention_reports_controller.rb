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

    # 获取日期范围内每天的注册用户
    @retention_data = AppUser.where("DATE(created_at) BETWEEN ? AND ?", @start_date, @end_date)
                             .group("DATE(created_at)")
                             .count
                             .map { |reg_date, reg_count|
      {
        "reg_date" => reg_date.to_s,
        "registered" => reg_count,
        "day1_retained" => 0,
        "day7_retained" => 0,
        "day30_retained" => 0
      }
    }.sort_by { |r| r["reg_date"] }.reverse
  end
end

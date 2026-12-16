class Statistic::ReadingReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      items = @resource.group("stat_date").select(
        "stat_date",
        "COUNT(*) as reader_count",
        "SUM(session_count) as total_sessions",
        "SUM(total_duration_seconds) as total_duration",
        "SUM(books_read_count) as total_books",
        "SUM(completed_books_count) as completed_books",
        "AVG(avg_duration_seconds) as avg_duration",
        "AVG(completion_rate) as avg_completion_rate"
      ).order("stat_date desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
        {
          record_date: r.stat_date,
          reader_count: r.reader_count,
          total_sessions: r.total_sessions,
          total_duration_min: (r.total_duration.to_f / 60).round(1),
          avg_duration_min: (r.avg_duration.to_f / 60).round(1),
          total_books: r.total_books,
          completed_books: r.completed_books,
          avg_completion_rate: r.avg_completion_rate ? "#{r.avg_completion_rate.to_f.round(1)}%" : "0%"
        }
      }
      render json: {data: items, code: 0, count: @resource.group("stat_date").count}
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "阅读行为统计.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "阅读行为统计"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[日期 阅读人数 总阅读次数 总时长(分钟) 人均时长(分钟) 阅读书籍数 完读书籍数 完读率]

    idx = 1
    @resource.group("stat_date").select(
      "stat_date",
      "COUNT(*) as reader_count",
      "SUM(session_count) as total_sessions",
      "SUM(total_duration_seconds) as total_duration",
      "SUM(books_read_count) as total_books",
      "SUM(completed_books_count) as completed_books",
      "AVG(avg_duration_seconds) as avg_duration",
      "AVG(completion_rate) as avg_completion_rate"
    ).order("stat_date desc").each do |r|
      sheet1.row(idx).concat [r.stat_date, r.reader_count, r.total_sessions, (r.total_duration.to_f / 60).round(1), (r.avg_duration.to_f / 60).round(1), r.total_books, r.completed_books, "#{r.avg_completion_rate.to_f.round(1)}%"]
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

    @resource = DailyReadingStat.where(stat_date: @start_date.to_s..@end_date.to_s)
  end
end

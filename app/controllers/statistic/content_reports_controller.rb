class Statistic::ContentReportsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      items = @resource.select(
        "stat_date", "content_type",
        "SUM(clicks_count) as total_clicks",
        "SUM(reads_count) as total_reads",
        "SUM(valid_plays_count) as total_plays",
        "SUM(completed_plays_count) as total_completed",
        "SUM(read_users_count) as read_users",
        "SUM(play_users_count) as play_users",
        "SUM(completed_users_count) as completed_users",
        "AVG(completion_rate) as avg_completion_rate"
      ).group("stat_date", "content_type").order("stat_date desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
        {
          record_date: r.stat_date,
          content_type: r.content_type,
          total_clicks: r.total_clicks,
          total_reads: r.total_reads,
          total_plays: r.total_plays,
          total_completed: r.total_completed,
          read_users: r.read_users,
          play_users: r.play_users,
          completed_users: r.completed_users,
          completion_rate: r.avg_completion_rate ? "#{r.avg_completion_rate.to_f.round(1)}%" : "0%"
        }
      }
      render json: {data: items, code: 0, count: @resource.group("stat_date", "content_type").count}
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "内容消费统计.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "内容消费统计"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[日期 内容类型 点击量 阅读量 有效播放 完播次数 阅读人数 播放人数 完读人数 完读率]

    idx = 1
    @resource.select(
      "stat_date", "content_type",
      "SUM(clicks_count) as total_clicks",
      "SUM(reads_count) as total_reads",
      "SUM(valid_plays_count) as total_plays",
      "SUM(completed_plays_count) as total_completed",
      "SUM(read_users_count) as read_users",
      "SUM(play_users_count) as play_users",
      "SUM(completed_users_count) as completed_users",
      "AVG(completion_rate) as avg_completion_rate"
    ).group("stat_date", "content_type").order("stat_date desc").each do |r|
      sheet1.row(idx).concat [r.stat_date, r.content_type, r.total_clicks, r.total_reads, r.total_plays, r.total_completed, r.read_users, r.play_users, r.completed_users, "#{r.avg_completion_rate.to_f.round(1)}%"]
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

    @resource = DailyContentStat.where(stat_date: @start_date.to_s..@end_date.to_s).where.not(content_type: nil)
  end
end

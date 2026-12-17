class Statistic::BookRankingsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      if @view_by_day
        items = @resource.group("stat_date", "book_id").select(
          "stat_date", "book_id",
          "SUM(clicks_count) as clicks",
          "SUM(reads_count) as total_reads",
          "SUM(read_users_count) as total_readers",
          "SUM(total_duration_seconds) as total_duration",
          "SUM(valid_plays_count) as total_plays",
          "SUM(completed_plays_count) as total_completed",
          "SUM(completed_users_count) as completed_users"
        ).order("stat_date desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
          readers = r.total_readers.to_i
          completed = r.completed_users.to_i
          {
            record_date: r.stat_date,
            book_name: @book_names[r.book_id] || "未知图书(#{r.book_id})",
            category: @book_categories[r.book_id] || "-",
            clicks: r.clicks.to_i,
            total_readers: readers,
            total_reads: r.total_reads.to_i,
            total_duration_min: (r.total_duration.to_i / 60.0).round(1),
            completion_rate: readers > 0 ? "#{(completed.to_f / readers * 100).round(1)}%" : "0%",
          }
        }
        render json: {data: items, code: 0, count: @resource.group("stat_date", "book_id").count}
      else
        items = @resource.group("book_id").select(
          "book_id",
          "SUM(clicks_count) as clicks",
          "SUM(reads_count) as total_reads",
          "SUM(read_users_count) as total_readers",
          "SUM(total_duration_seconds) as total_duration",
          "SUM(valid_plays_count) as total_plays",
          "SUM(completed_plays_count) as total_completed",
          "SUM(completed_users_count) as completed_users"
        ).order("clicks desc").paginate(page: params[:page], per_page: params[:limit]).map { |r|
          readers = r.total_readers.to_i
          completed = r.completed_users.to_i
          {
            book_name: @book_names[r.book_id] || "未知图书(#{r.book_id})",
            category: @book_categories[r.book_id] || "-",
            clicks: r.clicks.to_i,
            total_readers: readers,
            total_reads: r.total_reads.to_i,
            total_duration_min: (r.total_duration.to_i / 60.0).round(1),
            completion_rate: readers > 0 ? "#{(completed.to_f / readers * 100).round(1)}%" : "0%",
          }
        }
        render json: {data: items, code: 0, count: @resource.group("book_id").count}
      end
    end
  end

  def export
    respond_to do |format|
      format.xls do
        send_data(xls_content_for,
                    type: "text/excel;charset=utf-8; header=present",
                    filename: "图书排行.xls")
      end
      format.html
    end
  end

  private

  def xls_content_for
    xls_report = StringIO.new
    book = Spreadsheet::Workbook.new
    sheet1 = book.create_worksheet name: "图书排行"

    blue = Spreadsheet::Format.new color: :black, weight: :normal, size: 12
    if @view_by_day
      sheet1.row(0).concat %w[日期 书名 分类 点击量 阅读人数 阅读次数 时长(分钟) 完读率]
      @resource.group("stat_date", "book_id").select(
        "stat_date", "book_id",
        "SUM(clicks_count) as clicks",
        "SUM(reads_count) as total_reads",
        "SUM(read_users_count) as total_readers",
        "SUM(total_duration_seconds) as total_duration",
        "SUM(completed_users_count) as completed_users"
      ).order("stat_date desc").each do |r|
        readers = r.total_readers.to_i
        completed = r.completed_users.to_i
        sheet1.row(sheet1.rows.size).concat [
          r.stat_date,
          @book_names[r.book_id] || "未知图书(#{r.book_id})",
          @book_categories[r.book_id] || "-",
          r.clicks.to_i, readers, r.total_reads.to_i,
          (r.total_duration.to_i / 60.0).round(1),
          readers > 0 ? "#{(completed.to_f / readers * 100).round(1)}%" : "0%"
        ]
      end
    else
      sheet1.row(0).concat %w[书名 分类 点击量 阅读人数 阅读次数 时长(分钟) 完读率]
      @resource.group("book_id").select(
        "book_id",
        "SUM(clicks_count) as clicks",
        "SUM(reads_count) as total_reads",
        "SUM(read_users_count) as total_readers",
        "SUM(total_duration_seconds) as total_duration",
        "SUM(completed_users_count) as completed_users"
      ).order("clicks desc").each do |r|
        readers = r.total_readers.to_i
        completed = r.completed_users.to_i
        sheet1.row(sheet1.rows.size).concat [
          @book_names[r.book_id] || "未知图书(#{r.book_id})",
          @book_categories[r.book_id] || "-",
          r.clicks.to_i, readers, r.total_reads.to_i,
          (r.total_duration.to_i / 60.0).round(1),
          readers > 0 ? "#{(completed.to_f / readers * 100).round(1)}%" : "0%"
        ]
      end
    end

    book.write xls_report
    xls_report.string
  end

  def get_data
    @start_date = Time.now.to_date - 30.days
    @end_date = Time.now.to_date
    @view_by_day = params[:view_by] == "day"
    @category = params[:category].presence

    if params[:start_date].present?
      @start_date = Date.parse(params[:start_date])
    end
    if params[:end_date].present?
      @end_date = Date.parse(params[:end_date])
    end

    scope = DailyContentStat.where(stat_date: @start_date.to_s..@end_date.to_s)
    if @category.present?
      scope = scope.joins(:book).where(books: { category_id: @category })
    end
    @resource = scope

    @book_names = Book.all.each_with_object({}) { |b, h| h[b.id] = b.name }
    @book_categories = Book.includes(:category).each_with_object({}) { |b, h| h[b.id] = b.category&.name }
    @categories = Category.all
  end
end

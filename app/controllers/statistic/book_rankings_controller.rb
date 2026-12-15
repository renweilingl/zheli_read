class Statistic::BookRankingsController < ApplicationController
  before_action :require_login
  before_action :get_data

  def index
    if request.xhr?
      items = @resource.includes(:book).order(weekly_readers: :desc).paginate(page: params[:page], per_page: params[:limit]).map { |bs|
        {
          book_name: bs.book&.name || "未知图书(#{bs.book_id})",
          category: bs.book&.category&.name || "-",
          total_readers: bs.total_readers,
          total_reads: bs.total_reads,
          total_duration_min: (bs.total_duration_seconds / 60.0).round(1),
          completion_rate: "#{(bs.completion_rate.to_f * 100).round(1)}%",
          weekly_readers: bs.weekly_readers,
          weekly_reads: bs.weekly_reads,
          monthly_readers: bs.monthly_readers
        }
      }
      render json: {data: items, code: 0, count: @resource.count}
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
    sheet1.row(0).default_format = blue
    sheet1.row(0).concat %w[书名 分类 总阅读人数 总阅读次数 总时长(分钟) 完读率 近7天阅读人数 近7天阅读次数 近30天阅读人数]

    idx = 1
    @resource.includes(:book).order(weekly_readers: :desc).each do |bs|
      sheet1.row(idx).concat [bs.book&.name || "未知图书(#{bs.book_id})", bs.book&.category&.name || "-", bs.total_readers, bs.total_reads, (bs.total_duration_seconds / 60.0).round(1), "#{(bs.completion_rate.to_f * 100).round(1)}%", bs.weekly_readers, bs.weekly_reads, bs.monthly_readers]
      idx += 1
    end

    book.write xls_report
    xls_report.string
  end

  def get_data
    @resource = BookStats.all
  end
end

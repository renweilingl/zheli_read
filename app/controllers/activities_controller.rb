class ActivitiesController < ApplicationController
  before_action :require_login
  before_action :set_activity, only: [:show, :edit, :update, :destroy, :h5_edit, :h5_update]

  layout "h5_editor", only: [:h5_edit]

  # 配置台填的是运营本地时间且不带时区，排期统一按北京时间换算
  SCHEDULE_ZONE = "Asia/Shanghai"

  def index
    @per_page = params[:per_page] || 20

    @activities = Activity.all.paginate(page: params[:page], per_page: @per_page)
  end

  def new
    @activity = Activity.new
  end

  def create
    @activity = Activity.new(activity_params)
    if @activity.save
      flash[:notice] = "活动创建成功！"
      redirect_to :activities
    else
      flash.now[:alert] = "活动创建失败：#{@activity.errors.full_messages.join(', ')}"
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @activity.update!(activity_params)
      redirect_to :activities, notice: '活动内容更新成功。'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    #@activity.destroy
    redirect_to :activities, notice: '删除成功。'
  end

  # H5 活动页配置台
  def h5_edit
    @packages = Package.where(is_delete: false).order("id asc")
    # 落库的排期是秒级时间戳，配置台仍按 datetime-local 字符串渲染，读出来时转回去
    @h5_config = config_for_form(@activity.h5_contents)
  end

  def h5_update
    raw_contents = params[:h5_contents].to_s

    if raw_contents.blank?
      render json: { success: false, message: '配置内容不能为空' }
      return
    end

    # 图片存的是 OSS 直链，正常配置远小于此；超限基本是把 base64 图片塞进了 JSON
    if raw_contents.bytesize > 2.megabytes
      render json: { success: false, message: '配置内容超过 2MB，请确认图片是上传后的链接而不是 base64 数据' }
      return
    end

    contents = begin
      JSON.parse(raw_contents)
    rescue JSON::ParserError
      nil
    end

    unless contents.is_a?(Hash)
      render json: { success: false, message: '配置内容不是合法的 JSON 对象' }
      return
    end

    # 先用字面排期同步 datetime 字段，再把排期转成时间戳，最后一起落库
    sync_schedule_times(contents)
    stamp_schedule(contents)
    @activity.h5_contents = contents
    if @activity.save
      render json: { success: true, message: '保存成功' }
    else
      render json: { success: false, message: "保存失败：#{@activity.errors.full_messages.join(', ')}" }
    end
  end

  private
  def set_activity
    @activity = Activity.find params[:id]
  end
  def activity_params
    params.require(:activity).permit(
      :content, :start_date, :deatline_date
    )
  end
  # H5 配置里的排期同步回 start_date / deatline_date（datetime 字段，时分秒一起存），
  # 活动列表的生效状态靠这两个字段判断
  def sync_schedule_times(contents)
    schedule = contents["schedule"]
    return unless schedule.is_a?(Hash)
    start_time = config_time(schedule["startTime"])
    deatline_time = config_time(schedule["endTime"])
    @activity.start_date = start_time if start_time
    @activity.deatline_date = deatline_time if deatline_time
  end
  # 配置里是 datetime-local 的 "2027-06-01T09:30"，按字面取值不做时区换算，
  # 存进 datetime 字段后读出来仍是 09:30；只给日期时按 00:00:00 处理。
  # 已经是时间戳的按北京时间还原成同样的字面值。解析不出来就跳过，避免清空已有值
  def config_time(value)
    if value.is_a?(Integer)
      beijing = ActiveSupport::TimeZone[SCHEDULE_ZONE].at(value)
      return Time.zone.local(beijing.year, beijing.month, beijing.day, beijing.hour, beijing.min, beijing.sec)
    end
    matched = value.to_s.match(/\A(\d{4})-(\d{1,2})-(\d{1,2})(?:[T ](\d{1,2}):(\d{2})(?::(\d{2}))?)?/)
    return nil unless matched
    year, month, day, hour, min, sec = matched.captures.map(&:to_i)
    Time.zone.local(year, month, day, hour, min, sec)
  rescue ArgumentError
    nil
  end
  # 排期转成秒级时间戳落库；解析不出来的原样保留，不静默丢数据
  def stamp_schedule(contents)
    schedule = contents["schedule"]
    return unless schedule.is_a?(Hash)
    %w[startTime endTime].each do |key|
      stamp = to_epoch_seconds(schedule[key])
      schedule[key] = stamp unless stamp.nil?
    end
  end
  def to_epoch_seconds(value)
    return value if value.is_a?(Integer)
    ActiveSupport::TimeZone[SCHEDULE_ZONE].parse(value.to_s)&.to_i
  rescue ArgumentError
    # 像 "2027-13-45T99:99" 这种越界值 TimeZone#parse 会抛异常而不是返回 nil
    nil
  end
  # 读取时把时间戳转回 datetime-local 字符串，配置台的交互与显示保持原样
  def config_for_form(contents)
    return contents unless contents.is_a?(Hash)
    config = contents.deep_dup
    schedule = config["schedule"]
    return config unless schedule.is_a?(Hash)
    %w[startTime endTime].each do |key|
      schedule[key] = to_form_value(schedule[key])
    end
    config
  end
  def to_form_value(value)
    return value unless value.is_a?(Integer)
    ActiveSupport::TimeZone[SCHEDULE_ZONE].at(value).strftime("%Y-%m-%dT%H:%M")
  end
end

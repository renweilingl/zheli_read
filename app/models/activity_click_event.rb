# frozen_string_literal: true

# 活动点击事件 — 记录用户在活动页的行为链路
# == Schema Information
#
# Table name: activity_click_events
#
#  id           :bigint           not null, primary key
#  activity_id  :bigint           not null,  活动ID
#  app_user_id  :bigint           not null,  用户ID
#  event_type   :string(32)       not null,  h5_enter/banner_click/bottom_bar_click/order_submit/payment_success
#  order_id     :bigint                    订单ID（下单/支付时关联）
#  package_id   :integer                   套餐ID
#  device       :string(16)       default("phone"), 设备类型: phone/pad
#  metadata     :json                      额外信息
#  stat_date    :string(255)      not null, 日期 YYYY-MM-DD
#  created_at   :datetime         not null
#
class ActivityClickEvent < ApplicationRecord
  belongs_to :activity
  belongs_to :app_user
  belongs_to :order, optional: true

  scope :by_activity, ->(id) { where(activity_id: id) }
  scope :by_event_type, ->(type) { where(event_type: type) }
  scope :by_date_range, ->(s, e) { where(stat_date: s.to_s..e.to_s) }
end

# frozen_string_literal: true

class CreateActivityClickEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :activity_click_events do |t|
      t.bigint   :activity_id, null: false, comment: '活动ID'
      t.bigint   :app_user_id, null: false, comment: '用户ID'
      t.string   :event_type,  limit: 32, null: false, comment: '事件类型: h5_enter/banner_click/bottom_bar_click/order_submit/payment_success'
      t.bigint   :order_id,                comment: '订单ID（下单/支付时关联）'
      t.integer  :package_id,              comment: '套餐ID'
      t.string   :device,     limit: 16, default: 'phone', comment: '设备类型: phone/pad'
      t.json     :metadata,                comment: '额外信息'
      t.string   :stat_date,  null: false, comment: '日期 YYYY-MM-DD'
      t.datetime :created_at, null: false
    end

    add_index :activity_click_events, %i[activity_id event_type], name: 'idx_activity_click_events_activity_event'
    add_index :activity_click_events, %i[app_user_id stat_date], name: 'idx_activity_click_events_user_date'
    add_index :activity_click_events, :order_id, name: 'idx_activity_click_events_order'
  end
end

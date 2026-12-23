/// 接口名，定义统一加前缀cmd
enum MDCmd {
  // v4刷题
  cmdPracticeHome('oq/v1/home'),
  cmdPracticeSessions('oq/v1/sessions/list'),
  cmdPracticeWrongList('oq/v1/wrong/list'),
  cmdPracticeFavorites('oq/v1/favorites/list'),
  cmdPracticeStart('oq/v1/sessions/start'),
  cmdPracticeView('oq/v1/sessions/view'),
  cmdPracticeAnswer('oq/v1/sessions/answer'),
  cmdPracticeFinish('oq/v1/sessions/finish'),
  cmdPracticeSetFavorite('oq/v1/favorites/set'),

  // v3 资讯
  cmdArticleFavorite('add_news_collection'), // add_news_collection
  cmdArticleNewsCate('news_cate'),
  cmdArticleNewsList('news_list'),
  cmdArticleNewsDetail('news_detail'),
  cmdArticleFilters('zs_news_filters'),
  cmdSearch('search'),
  cmdSearchRecomArticle('news_list_recommend'),

  // v2
  cmdThirdLogin('zs_third_login'), // third_login
  cmdBindThird('zs_bind_third'), // new_bind_third
  cmdBindMobile('zs_bind_mobile'), // bind_mobile
  cmdBindGuest('zs_bind_guest'), // bind_mobile_yk
  cmdThirdSiqt('zs_third_siqt'), // third_login_siqt
  cmdPopUp('zs_pop_up'), // pop_up
  cmdRemind('zs_remind'), // remind
  cmdPopUpReport('zs_pop_up_report'), // pop_up_close
  cmdRemindReport('zs_remind_report'), // add_pop_up_two
  cmdVideoDurationReport('zs_video_duration_report'), // course_lb_schedule
  cmdCheckCourse('zs_check_course'), // check_course
  cmdOss('zs_oss'), // oss_info
  cmdZyList('zs_zy_list'), // course_zy_list
  cmdZyLog('zs_zy_log'), // zy_list
  cmdZyPublic('zs_zy_public'), // my_zy_show
  cmdZySubmit('zs_zy_submit'), // zy_submit_new

  // v1
  cmdCourseIosOrders('zs_course_orders'), // course_dj_list
  cmdCourseOrders('zs_mine_order'), // new_my_order
  cmdCourseOrderConfirm('zs_confirm_order'), // course_confirm_order
  cmdCourseGenerateOrder('zs_generate_order'), // course_generate_order
  cmdCourseOrderJump('zs_order_jump'), // course_order_jump
  cmdCoursePayment('zs_payment'), // course_payment
  cmdCourseGetPay('zs_pay_mthod'), // get_pay
  cmdCourseDelOrder('zs_delete_order'), // del_order
  cmdCourseOrderFakeDel('zs_fake_order'), // order_fake_del

  cmdMemberInfo('zs_member_info'), // member_info
  cmdLogin('zs_login'), // login_v2
  cmdCourseDetail('zs_course_detail'), // course_detail
  cmdMyCourses('zs_my_courses'), // new_my_course 1.1.3废弃，改成kc_list
  cmdHome('home_ios'),
  cmdSendCode('zs_send_code'), // send_sms_code
  cmdForgotPwd('zs_forgot_pwd'), // forgot_pwd
  cmdLoginGuest('zs_login_guest'), // login_yk
  cmdVersion('zs_version'), // check_ver
  cmdModifyNick('zs_modify_nick'), // my_nickname
  cmdModifyAvatar('zs_modify_avatar'), // my_avatar
  cmdLogout('zs_logout'), // logout
  cmdModifyPwd('zs_modify_pwd'), // my_pwd
  cmdLogoff('zs_logoff'), // account_off
  cmdCollects('zs_collects'), // collection_list
  cmdFeedback('zs_feedback'), // feedback
  cmdIapProducts('zs_iap_products'), // recharge_products
  cmdIapOrders('zs_iap_orders'), // iap_money_log_list
  cmdIapCreateOrder('zs_iap_create_order'), // create_recharge_order
  cmdIapVerifyOrder('zs_iap_verify_order'), // iap_order
  cmdCourseList('zs_course_list'), // course_list_new
  cmdDateCourses('zs_date_courses'), // my_appointment
  cmdCancelYdy('zs_cancel_ydy'), // cancel_appointment
  cmdCoursePrebookRecords('zs_ydy_records'), // zs_ydy_records
  cmdCoursePrebookList('kc_list'),
  cmdPrebokYdy('zs_prebok_ydy'), // ydy_appointment
  cmdMonthDate('zs_month_date'), // my_appointment_date
  cmdJoinGk('zs_join_gk'), // gk_add
  cmdOssUrl('zs_oss_url'), // update_oss_url
  cmdCourseFiles('zs_course_files'), // course_file_list
  cmdCourseFavorite('zs_course_favorite'), // add_course_collection
  cmdCourseConfirmIos('zs_course_confirm_ios'), // kc_confirm
  cmdCoursPay('zs_cours_pay'), // cours_pay
  cmdPlayback('zs_playback'), // get_hf_data
  cmdLive('zs_live'); // get_live_data

  const MDCmd(this.value);

  final String value;
}

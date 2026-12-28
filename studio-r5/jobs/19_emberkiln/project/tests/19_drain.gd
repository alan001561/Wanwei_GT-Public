extends RefCounted

# 逐步实走会在一个引擎帧内推进几分钟路程。此帧的 delta 可能已大于混音缓冲，
# 因此从释放节点之后再等一小段真实时钟，不能拿模拟步长当声音线程退出的凭据。
static func settle(tree: SceneTree) -> void:
	await tree.process_frame
	var due := Time.get_ticks_msec()+235
	while Time.get_ticks_msec()<due:
		await tree.process_frame

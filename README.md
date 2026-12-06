# 计算机

未开启密码时，启动直接进入应用管理。在「个人中心」开启密码保护并确认六位密码后，启动会显示计算机。点击计算机上的「应用管理」并输入正确密码即可解锁，输错会返回计算机。解锁后可在「个人中心」关闭密码保护。在应用管理页点右上角加号新建分组，在编辑页命名并使用系统选择器逐个勾选 App。每个分组可以独立打开或关闭隐藏开关。一个 App 同时属于多个分组时，只要其中一组仍开启隐藏，限制就会保留。开启密码保护时，退出到后台后需要再次解锁。

## 用 Mac 构建和安装

1. 在 Xcode 中打开 `AppPrivacy.xcodeproj`，选择 AppPrivacy target。
2. 在 Signing & Capabilities 中选开发团队，并把 Bundle Identifier 改成团队下可用的唯一值。工程已声明 Family Controls 权限。
3. 连接 iOS 16 或更新版本的 iPhone，选择该设备并运行。首次使用时在手机上同意授权。
4. 如需导出 IPA，在 Xcode 中选择通用 iOS 设备并执行 Product → Archive，再从 Organizer 导出。用于分发的签名描述文件需要包含苹果批准的 Family Controls 分发权限，安装范围由签名方式决定。

真机验证时先选一个普通第三方 App，打开所在分组的隐藏开关后检查主屏幕、App 资源库及搜索，再关闭开关并确认可以打开。退出后台再打开，确认密码页重新出现。

当前图标为原创占位图。取得图一原文件后，可将其转换为 1024×1024 的无透明通道 PNG，替换 AppIcon.appiconset 中的 AppIcon.png。密码页采用了原创深色计算器风格布局。

## 用 Codemagic 云端生成 Ad Hoc IPA

1. 将本工程目录里的文件放到 Codemagic 能访问的代码仓库根目录，确保 `codemagic.yaml` 位于根目录。
2. 使用 Apple Developer Program 团队注册 App ID 和测试 iPhone 的 UDID，为 App ID 获取 Family Controls 分发权限。创建包含该设备和权限的 Ad Hoc 描述文件。若改用自己的 Bundle ID，请将 `App/Build.xcconfig` 和 `codemagic.yaml` 中的值一起改掉。
3. 在 Codemagic 的 Code Signing Identities 中配置对应的 Apple Distribution 签名证书及其私钥和 Ad Hoc 描述文件。请在服务的安全设置里录入签名资料。
4. 运行 `AppPrivacy Ad Hoc IPA` 工作流。成功后在 Artifacts 下载签名 IPA。安装目标必须在描述文件的设备列表中。

此工作流只生成构建产物，未配置上传或发布。

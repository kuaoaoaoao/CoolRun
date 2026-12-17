import CoolRunCore
import Foundation

// MARK: - Provider 类型

// MARK: - 凭据存储

/// LLM 凭据存在本地加密文件里（见 `SecretStore`），不用钥匙串。
///
/// 原因：这个 app 是 ad-hoc 签名分发的，每次重新打包签名都会变，钥匙串 ACL
/// 认不出新签名，读取时会弹「想要使用您存储在钥匙串中的机密信息」并要求输入
/// 密码 —— 每装一次新版就弹一次，太烦。改成加密文件后不再有任何弹窗。
enum LLMKeychain {
    @discardableResult
    nonisolated static func save(_ value: String, account: String) -> Bool {
        SecretStore.save(value, account: account)
    }

    nonisolated static func load(account: String) -> String? {
        SecretStore.load(account)
    }

    nonisolated static func delete(account: String) {
        SecretStore.delete(account)
    }
}

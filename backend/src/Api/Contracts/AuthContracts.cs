namespace MangaManagement.Contracts;

public record DeviceInput(Guid DeviceId, string? DeviceName, string? Platform);
public sealed record PasswordInput(string? Email, string? Password, Guid DeviceId, string? DeviceName, string? Platform)
    : DeviceInput(DeviceId, DeviceName, Platform);
public sealed record GoogleInput(string? IdToken, Guid ChallengeId, Guid DeviceId, string? DeviceName, string? Platform)
    : DeviceInput(DeviceId, DeviceName, Platform);
public sealed record EmailRequestInput(string? Email);
public sealed record EmailProofInput(string? Email, string? Code, string? NewPassword);
public sealed record RefreshInput(string? RefreshToken);
public sealed record TokenPair(string AccessToken, string RefreshToken, int ExpiresIn, string TokenType, Guid UserId, Guid DeviceId, Guid SessionId);
public sealed record SessionIdentity(Guid UserId, Guid DeviceId, Guid SessionId);
public sealed class ApiFailure(int status, string code, string message) : Exception(message)
{
    public int Status { get; } = status;
    public string Code { get; } = code;
}

using System.Text.Json;
using Google.Apis.Auth;
using Microsoft.AspNetCore.WebUtilities;
using MangaManagement.Contracts;

namespace MangaManagement.Identity;

public sealed record GoogleIdentity(string Subject, string Email, string Nonce);

public interface IGoogleIdentityVerifier
{
    Task<GoogleIdentity> Verify(string token);
}

public sealed class GoogleIdentityVerifier(IdentitySettings settings) : IGoogleIdentityVerifier
{
    public async Task<GoogleIdentity> Verify(string token)
    {
        if (settings.GoogleClientIds.Length == 0)
            throw new ApiFailure(503, "GOOGLE_NOT_CONFIGURED", "La connexion Google n’est pas configurée.");
        try
        {
            var payload = await GoogleJsonWebSignature.ValidateAsync(token,
                new GoogleJsonWebSignature.ValidationSettings { Audience = settings.GoogleClientIds });
            if (!payload.EmailVerified || string.IsNullOrWhiteSpace(payload.Subject) || string.IsNullOrWhiteSpace(payload.Email))
                throw new InvalidJwtException("Missing verified identity.");
            // Only read extra claims after the library verified the complete signed token.
            using var claims = JsonDocument.Parse(WebEncoders.Base64UrlDecode(token.Split('.')[1]));
            var nonce = claims.RootElement.GetProperty("nonce").GetString();
            if (string.IsNullOrWhiteSpace(nonce) || nonce.Length > 200)
                throw new InvalidJwtException("Missing nonce.");
            return new(payload.Subject, payload.Email, nonce);
        }
        catch (Exception error) when (error is InvalidJwtException or FormatException or JsonException or KeyNotFoundException or ArgumentException or IndexOutOfRangeException or InvalidOperationException)
        {
            throw new ApiFailure(401, "INVALID_GOOGLE_TOKEN", "Identité Google invalide.");
        }
    }
}

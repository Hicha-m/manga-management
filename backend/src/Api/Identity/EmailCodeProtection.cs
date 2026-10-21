using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.DataProtection;

namespace MangaManagement.Identity;

// A plain hash of six digits can be brute-forced from a database dump. Protect the
// verifier with a server key held by Data Protection outside the database/repository.
public sealed class EmailCodeProtection(IDataProtectionProvider protection)
{
    private IDataProtector For(string proofId) => protection.CreateProtector("account-code.v2", proofId);
    public string Protect(string proofId, string code) => For(proofId).Protect(IdentityService.Hash(code));
    public bool Matches(string proofId, string protectedHash, string code) =>
        CryptographicOperations.FixedTimeEquals(Encoding.ASCII.GetBytes(For(proofId).Unprotect(protectedHash)),
            Encoding.ASCII.GetBytes(IdentityService.Hash(code)));
}

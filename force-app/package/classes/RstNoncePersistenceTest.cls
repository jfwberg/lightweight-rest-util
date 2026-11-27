/** @description Cross-package publication, delivery, expiry and scope regression tests. */
@IsTest
private class RstNoncePersistenceTest {
    @TestSetup
    static void setup(){
        List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
        for(PermissionSet permission : [SELECT Id FROM PermissionSet WHERE NamespacePrefix = 'oauth'
            AND Name IN ('Nonce_Admin', 'Nonce_Read_Own', 'Nonce_Read_Shared', 'Nonce_Write_Own', 'Nonce_Write_Shared')]){
            assignments.add(new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = permission.Id));
        }
        insert assignments;
        System.runAs(new User(Id = UserInfo.getUserId())){
            oauth.NonceAdmin.initialize();
        }
    }

    private static oauth.NonceContext context(){
        return oauth.NonceStore.createContext('rest-resource-test', 'provider', 'client', 'https://example.com', 'thumbprint');
    }

    private static HttpResponse response(Integer status, String nonce){
        HttpResponse value = new HttpResponse();
        value.setStatusCode(status);
        if(nonce != null){ value.setHeader('DPoP-Nonce', nonce); }
        return value;
    }

    @IsTest
    static void persistsLatestNonceInSelectedScope(){
        oauth.NonceContext identity = context();
        Rst own = new Rst().setDPoPCertificate('Key').setDPoPNonceContext(identity, false).setDPoPNonceTtlSeconds(300);
        Rst shared = new Rst().setDPoPCertificate('Key').setDPoPNonceContext(identity, true).setDPoPNonceTtlSeconds(600);
        own.captureDPoPNonce(response(401, 'challenge'));
        own.captureDPoPNonce(response(200, ' next '));
        shared.captureDPoPNonce(response(401, 'shared-challenge'));
        shared.captureDPoPNonce(response(200, null));
        Test.startTest();
        own.publishDPoPNonce();
        shared.publishDPoPNonce();
        Assert.isNull(oauth.NonceStore.read(identity), 'Publication must not synchronously persist.');
        Assert.isNull(oauth.NonceStore.readShared(identity));
        Test.getEventBus().deliver();
        Test.stopTest();
        oauth.NonceValue ownValue = oauth.NonceStore.read(identity);
        oauth.NonceValue sharedValue = oauth.NonceStore.readShared(identity);
        Assert.isNotNull(ownValue);
        Assert.isNotNull(sharedValue);
        Assert.areEqual(' next ', ownValue.getNonce());
        Assert.areEqual('shared-challenge', sharedValue.getNonce());
        Assert.areEqual(own.dpopNonceObtainedAt, ownValue.getObtainedAt());
        Assert.areEqual(ownValue.getObtainedAt().addSeconds(300), ownValue.getExpiresAt());
        Assert.areEqual(sharedValue.getObtainedAt().addSeconds(600), sharedValue.getExpiresAt());
    }

    @IsTest
    static void disabledPersistenceAndMissingResponseNonceDoNotWrite(){
        oauth.NonceContext identity = context();
        Rst disabled = new Rst().setDPoPCertificate('Key').setDPoPNonceContext(identity, false);
        disabled.captureDPoPNonce(response(200, 'local'));
        Rst absent = new Rst().setDPoPCertificate('Key').setDPoPNonceContext(identity, true)
            .setDPoPNonce('initial').setDPoPNonceTtlSeconds(300);
        absent.captureDPoPNonce(response(200, null));
        Test.startTest();
        disabled.publishDPoPNonce();
        absent.publishDPoPNonce();
        Test.getEventBus().deliver();
        Test.stopTest();
        Assert.isNull(oauth.NonceStore.read(identity));
        Assert.isNull(oauth.NonceStore.readShared(identity));
    }
}

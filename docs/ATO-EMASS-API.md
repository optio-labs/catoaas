 Based on the real eMASS API from your research notes, here's the full mock API map:                                     
                                                                                                                          
  eMASS Mock API — Endpoint Map                                                                                           
                                                                                                                          
  AUTHENTICATION                                                                                                          
    POST   /api/api-key                              Register API client     ✓ done                                       
                                                                                                                          
  SYSTEMS                                                                                                                 
    GET    /api/systems                               List all systems        new                                         
    GET    /api/systems/{id}                          Get system details      new                                         
    POST   /api/systems                               Create system           new                                         
                                                                                                                          
  ASSETS (Hardware Baseline)                                                                                              
    GET    /api/systems/{id}/hw-baseline              List registered assets  new                                         
    PUT    /api/systems/{id}/hw-baseline              Register/update asset   new                                         
                                                                                                                          
  SCAN RESULTS (core cATO endpoint)                                                                                       
    POST   /api/systems/{id}/device-scan-results      Upload .ckl/.cklb      ✓ done                                       
    GET    /api/systems/{id}/device-scan-results      List ingested scans    ✓ done                                       
                                                                                                                          
  TEST RESULTS (structured findings)                                                                                      
    POST   /api/systems/{id}/test-results             Push CCI test results   new                                         
    GET    /api/systems/{id}/test-results             List test results       new                                         
                                                                                                                          
  CONTROLS                                                                                                                
    GET    /api/systems/{id}/controls                 List NIST controls      new                                         
    PUT    /api/systems/{id}/controls                 Update control status   new                                         
                                                                                                                          
  POA&M (Plan of Action & Milestones)                                                                                     
    GET    /api/systems/{id}/poams                    List POA&Ms             new                                         
    POST   /api/systems/{id}/poams                    Create POA&M            new                                         
    PUT    /api/systems/{id}/poams                    Update POA&M            new                                         
    DELETE /api/systems/{id}/poams                    Delete POA&M            new                                         
                                                                                                                          

CONTAINER SCANS (future — Kube)                                                                                         
    POST   /api/systems/{id}/container-scan-results   Upload container scan   new                                         
                                                                                                                          
  ARTIFACTS                                                                                                               
    POST   /api/systems/{id}/artifacts                Upload evidence file    new                                         
    GET    /api/systems/{id}/artifacts                List artifacts          new                                         
    DELETE /api/systems/{id}/artifacts                Delete artifact         new                                         
                                                                                                                          
  DASHBOARD                                                                                                               
    GET    /                                          Web dashboard          ✓ done                                       
    GET    /health                                    Health check           ✓ done                                       
                                                                                                                          
  The data flow from our pipeline:                                                                                        
                                                                                                                          
  make stig-export  → .cklb files                                                                                         
  make emass-upload → POST /device-scan-results (upload CKLBs)                                                            
                    → eMASS validates asset metadata                                                                      
                    → eMASS maps findings to CCI → NIST controls                                                          
                    → eMASS auto-generates POA&Ms for failures                                                            
                    → ISSO reviews via GET /controls + GET /poams                                                         
                                                                                                                          
  The Go data model:                                                                                                      
                                                                                 

// Core entities                                                                                                        
  System       { ID, Name, Status, ATO_Status, Controls[] }                                                               
  Asset        { ID, Hostname, IP, MAC, FQDN, SystemID }                                                                  
  ScanResult   { ID, SystemID, AssetID, Filename, Findings[], Status }                                                    
  Control      { ID, CCI, Family, Title, Status, Implementations[] }                                                      
  POAMItem     { ID, SystemID, ControlID, Weakness, Milestone, Status }                                                   
  TestResult   { ID, SystemID, CCI, Result, TestDate }                                                                    
  Artifact     { ID, SystemID, Filename, Type, UploadDate }                                                               
                                                                                                
 Now rebuild and restart on the eMASS VM:

  make configure-emass                        
                                              
  The full API now has:                       
                                                                                                                          
  AUTH:        POST /api/api-key                                                                                          
  SYSTEMS:     GET/POST /api/systems, GET /api/systems/{id}                                                               
  ASSETS:      GET/PUT /api/systems/{id}/hw-baseline                                                                      
  SCANS:       POST/GET /api/systems/{id}/device-scan-results                                                             
  TESTS:       POST/GET /api/systems/{id}/test-results                                                                    
  CONTROLS:    GET/PUT /api/systems/{id}/controls                                                                         
  POA&Ms:      GET/POST/PUT/DELETE /api/systems/{id}/poams                                                                
  ARTIFACTS:   GET/POST/DELETE /api/systems/{id}/artifacts                                                                
  CONTAINERS:  POST /api/systems/{id}/container-scan-results                                                              
  DASHBOARD:   GET /                                                                                                      
  HEALTH:      GET /health                                                                                                
                                                                                                                          
  Auto-features:                                                                                                          
  - Auto-registers assets from CKL hostname/IP                                                                            
  - Auto-generates POA&Ms for failed STIG findings                                                                        
  - CCI → NIST control mapping                                                                                            
  - Dashboard shows scan history, assets, POA&Ms                                                                          
                                                                                                                          
  After make configure-emass, test from ATO:                                                                            
                                                                                                                          
  make emass-upload                                                                                                       
                                                                                                                          
  Then check the dashboard at http://emass:8080/                               


